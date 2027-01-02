#!/usr/bin/env node
// Opens the built Storybook the way a person does and checks the promises it makes:
// - a click on something on a recorded iOS screen shows its name, size, padding and token as the simulator measured them
//   (one example of each component and every flow of a product, because this is the slow part)
// - on every recorded screen each component can be chosen in Dev Mode, unless a bar or what is open lies over it
// - every canvas shows all of its screens, and the prototype of a flow walks to the end
// - the switch of a flow or an example shows every device that was recorded, as large as the first one, and remembers the choice
// - what is not recorded yet says so
// - the sidebar has only what somebody chooses from: no line repeats another one, 開始 has four at most, and what is not in
//   it can be reached by the links of a page
// - in a product, the pages of the library's components have their pictures and Dev Mode. The library was checked before it
//   was published, so one component is enough to see that this Storybook shows them; --library opens all
// - no page asks for anything from outside, because people look at it where there is no internet
// - every page of text appears without an error, its links lead somewhere, its code is the one that was written, and on a phone
//   nothing scrolls sideways. 找元件 leads to every component
// It also fails when an upgrade of @qijenchen/storybook-config stops reading our recordings.
//
//   node scripts/ios/check-storybook.mjs [--complete] [--library] [--pages] [--at=address]     (after npm run ios:convert and building Storybook)
//
// --pages looks only at the sidebar and the pages of text, which is enough after a change to those.
// With --at it opens the site there instead of the folder, such as one that came as a package
//
// Its pictures are in build/storybook-check.
import { existsSync, mkdirSync, readFileSync, rmSync } from 'node:fs'
import { cpus } from 'node:os'
import { join } from 'node:path'
import { gunzipSync } from 'node:zlib'
import { aboutStoryId, devices, faultSet, isSet } from '../../apps/template/src/ios/graph.ts'
import { launch } from './browser.mjs'
import { components, needsAll, recordings, reportMissing } from './definitions.mjs'
import { build, library, site, specifications, specs } from './project.mjs'
import { serve } from './serve.mjs'

const pictures = join(build, 'storybook-check')
rmSync(pictures, { recursive: true, force: true })
mkdirSync(pictures, { recursive: true })
const readJson = (path) => JSON.parse(readFileSync(join(site, path), 'utf8'))
const stories = Object.values(readJson('index.json').entries)
/** A new product has none. */
const isRecorded = existsSync(join(site, 'ui-flow/recordings.json'))
const recorded = isRecorded ? readJson('ui-flow/recordings.json') : {}

// In a folder of the site, as on GitHub Pages. Or one that somebody serves already.
const at = process.argv.find((one) => one.startsWith('--at='))?.slice('--at='.length)
const { server, address: base } = at ? { address: at } : await serve(site, { folder: '/library/' })

/** Only what never comes takes this long. A busy computer is no fault of the page. */
const patience = 120_000
const problems = []
const expect = (condition, message) => condition || problems.push(message)

const readFrame = (story, node) => JSON.parse(gunzipSync(readFileSync(join(site, 'ui-flow', story, node + '.spec.bin'))))

/** What of iOS lies over the page: bars, and what is open. A page that loads is one thing for iOS. */
const overPage = new Set([
  'NavigationBar', 'TabBar', 'Toolbar', 'Keyboard', 'Menu', 'Alert', 'ConfirmationDialog', 'Popover', 'Sheet', 'DatePicker',
  'QuickLookPreview', 'ProgressView',
])
/** Dev Mode must not say something else wherever somebody clicks on a component. */
function checkChoosable({ story, graph }) {
  for (const id of Object.keys(graph.nodes)) {
    const { width, height, hits, nodes } = readFrame(story, id)
    const above = (index) => (index === undefined ? [] : [index, ...above(nodes[index].parent)])
    const nameOf = (index) => nodes[index].spec.recorded.split(' · ')[0]
    const isOver = (index) => above(index).some((one) => {
      const { component, rect } = nodes[one].spec
      if (!component || component === 'Sheet') return overPage.has(nameOf(one))
      // A bar of the library is small and does not scroll. What fills the screen is a page, and not over one.
      return rect.width * rect.height < width * height / 2 && !above(one).some((outer) => ['List', 'ScrollView'].includes(nameOf(outer)))
    })
    for (const [left, top, right, bottom, index] of hits) {
      if (!nodes[index].spec.component) continue
      const covers = new Set()
      const steps = Array.from({ length: 9 }, (_, step) => (step + 0.5) / 9)
      const isFree = steps.some((across) => steps.some((down) => {
        const [x, y] = [left + (right - left) * across, top + (bottom - top) * down]
        const [, , , , first] = hits.find(([l, t, r, b]) => l <= x && x < r && t <= y && y < b)
        covers.add(first)
        return above(first).includes(index)
      }))
      if (isFree || [...covers].some(isOver)) continue
      problems.push(`${story}: on ${id} nobody can choose ${nodes[index].spec.recorded} in Dev Mode, only ${nodes[[...covers][0]].spec.recorded}`)
      return
    }
  }
}

/**
 * Where to click for each kind of component on a screen, at points that are really theirs. A few of each kind, because the
 * canvas can have a label of an arrow above one.
 */
function samples(story, node) {
  const frame = readFrame(story, node)
  const found = new Map()
  for (const [left, top, right, bottom, index] of frame.hits) {
    const { spec } = frame.nodes[index]
    const same = found.get(spec.component) ?? []
    if (!spec.component || same.length === 4) continue
    for (const [fx, fy] of [[0.5, 0.5], [0.5, 0.06], [0.03, 0.5], [0.97, 0.5], [0.5, 0.94]]) {
      const x = left + (right - left) * fx
      const y = top + (bottom - top) * fy
      const first = frame.hits.find(([l, t, r, b]) => l <= x && x < r && t <= y && y < b)
      if (first && frame.nodes[first[4]].host === index) {
        found.set(spec.component, [...same, { spec, x: x / frame.width, y: y / frame.height }])
        break
      }
    }
  }
  return [...found.values()]
}

const browser = await launch()
const desk = { width: 1440, height: 900 }
const phone = { width: 390, height: 844 }
const context = await browser.newContext({ viewport: desk })
const single = (story) => `${base}iframe.html?id=${story}&viewMode=story`

/** A page whose errors are told with the story that it shows. */
async function open(story, address, where = context) {
  const page = await where.newPage()
  page.story = story
  page.on('pageerror', (error) => problems.push(`${page.story}: ${String(error).slice(0, 200)}`))
  page.on('console', (message) => {
    if (message.type() !== 'error') return
    // The canvas asks for a recording that is not there yet.
    if (!isRecorded && message.location().url.endsWith('/ui-flow/recordings.json')) return
    if (missing.some(({ story }) => message.location().url.endsWith(`/ui-flow/${story}/anchors.json`))) return
    problems.push(`${page.story}: ${message.text().slice(0, 200)} ${message.location().url}`)
  })
  page.on('request', (request) => {
    if (!request.url().startsWith(base) && !/^(data|blob):/.test(request.url())) problems.push(`${page.story}: asks for something outside: ${request.url().slice(0, 200)}`)
  })
  await page.goto(address)
  return page
}

/**
 * Shows another story in a page that is there already, the way the sidebar does. That is much faster than loading it.
 * @param frame The frame of the story, when the page shows all of Storybook.
 */
async function show(page, story, frame = page) {
  // Storybook loads everything again when the story before is not finished.
  await frame.waitForFunction(() =>
    ['finished', 'errored'].includes(window.__STORYBOOK_PREVIEW__?.currentRender?.phase), null, { timeout: patience })
  page.story = story
  // It does not show a story again that is there already, such as the only one of a new product.
  if (await frame.evaluate((id) => window.__STORYBOOK_PREVIEW__.currentRender.id === id, story)) return
  const isRendered = await frame.evaluate(([storyId, event, longest]) => new Promise((done) => {
    const channel = window.__STORYBOOK_ADDONS_CHANNEL__
    const finish = (result) => {
      channel.off('storyFinished', listen)
      done(result)
    }
    const listen = (event) => event.storyId === storyId && finish(true)
    channel.on('storyFinished', listen)
    channel.emit(event, { storyId, viewMode: 'story' })
    setTimeout(finish, longest, false)
  }), [story, frame === page ? 'setCurrentStory' : 'selectStory', patience])
  if (!isRendered) problems.push(`${story}: Storybook does not render it`)
}

async function checkCanvas(canvas, { story, graph }) {
  const isThere = await canvas.locator('.uf-frame img').first().waitFor({ state: 'visible', timeout: patience })
    .then(() => true, () => false)
  if (!isThere) return problems.push(`${story}: the canvas stays empty`)
  expect((await canvas.locator('.uf-alert').count()) === 0, `${story}: the canvas reports a problem with the recording`)
  for (const id of Object.keys(graph.nodes)) {
    expect((await canvas.locator(`[data-step="${id}"] img`).count()) > 0, `${story}: the screen ${id} is not on the canvas`)
  }
}

async function checkAlone(recording, page) {
  await show(page, recording.story)
  await checkCanvas(page, recording)
}

/** Where something is, once the canvas has stopped moving. */
async function settled(page, target) {
  let last
  for (let try_ = 0; try_ < 50; try_ += 1) {
    const box = await target.boundingBox()
    if (box && last && ['x', 'y', 'width', 'height'].every((side) => box[side] === last[side])) return box
    last = box
    await page.waitForTimeout(100)
  }
  throw Error(`${page.story}: the canvas keeps moving`)
}

let clicks = 0
async function checkDevMode(recording, page) {
  const { name, story, graph } = recording
  await show(page, story, page.frames().find((frame) => frame.url().includes('/iframe.html')))
  const canvas = page.frameLocator('#storybook-preview-iframe')
  await checkCanvas(canvas, recording)
  const picture = canvas.locator(`[data-step="${graph.start}"] .uf-open img`).first()
  const panel = page.locator('.ds-devmode-root')
  /** What the panel does not show after a click on a component. */
  const absentAfterClick = async ({ spec, x, y }) => {
    // The canvas keeps its middle when the panel opens beside it, so a picture at its side goes out of sight.
    await picture.scrollIntoViewIfNeeded()
    const box = await settled(page, picture)
    await page.mouse.click(box.x + x * box.width, box.y + y * box.height)
    const wanted = [
      ['name', spec.component],
      ...[spec.rect.width, spec.rect.height].map((side) => ['size', side]),
      ...Object.values(spec.padding).filter(Boolean).map((side) => ['padding', side]),
      ...spec.tokenUsage.map(({ raw }) => ['token', raw]),
    ]
    // The panel fills up bit by bit.
    let absent = wanted
    for (const end = Date.now() + 5000; absent.length > 0 && Date.now() < end;) {
      await page.waitForTimeout(50)
      const shown = await panel.innerText({ timeout: 1000 }).catch(() => '')
      const numbers = (shown.match(/\d+(?:\.\d+)?/g) ?? []).map(Number)
      absent = wanted.filter(([, one]) =>
        typeof one === 'number' ? !numbers.some((number) => Math.abs(number - one) < 0.51) : !shown.includes(one))
    }
    return absent.map((fact) => fact.join(' '))
  }
  for (const same of samples(story, graph.start)) {
    let absent
    for (const sample of same) {
      absent = await absentAfterClick(sample)
      if (absent.length === 0) break
    }
    if (absent.length > 0) problems.push(`${story}: Dev Mode does not show of ${same[0].spec.component}: ${absent.join(', ')}`)
    clicks += 1
  }
  await page.screenshot({ path: join(pictures, `${name}.png`) })
}

/** The click-through behind “open the prototype”. */
async function checkPrototype({ story, graph }) {
  const last = graph.journeys[0].path.at(-1)
  const page = await open(story, `${single(story)}&args=node:${last}`)
  await page.locator(`[data-recorded-screen="${last}"][data-flow-ready="${last}"]`).waitFor({ timeout: patience })
    .catch(() => problems.push(`${story}: the prototype does not get to ${last}`))
  await page.close()
}

/** The switch: every device shows its own pictures, a point is nowhere smaller, and the choice is remembered. */
async function checkSwitch(boards) {
  const [first] = boards
  const own = await browser.newContext({ viewport: desk })
  const page = await open(first.story, single(first.story), own)
  const shows = ({ story, graph }) => page.locator(`[data-step="${graph.start}"] .uf-open img[data-full*="/${story}/"]`).first()
  const pointOn = async (board) => (await settled(page, shows(board))).width / (recorded[board.story] ?? library.pictures[board.story]).width
  try {
    const point = await pointOn(first)
    for (const board of boards.slice(1)) {
      await page.getByRole('radio', { name: devices[board.device].choice, exact: true }).click()
      await shows(board).waitFor({ timeout: patience })
      expect(await pointOn(board) > point * 0.95, `${board.story}: the screens are smaller than those of ${first.story}`)
    }
    // The line in the sidebar remembers the choice. The story of another device always opens on its own.
    await page.reload()
    await shows(first.line === first.story ? boards.at(-1) : first).waitFor({ timeout: patience })
  } catch (error) {
    problems.push(`${first.story}: the switch for the device does not work: ${error.message.slice(0, 200)}`)
  }
  await own.close()
}

/** What nobody recorded yet says so, instead of an empty canvas. */
async function checkWaiting({ story }, page) {
  await checkText({ id: story }, page)
  expect(await page.getByRole('heading', { name: '還沒有錄影' }).count() === 1, `${story}: does not say that it is not recorded yet`)
}

/** What somebody can choose. The tag is the one of the DS for what is not in the sidebar. */
const lines = stories.filter(({ tags = [] }) => !tags.includes('test-only'))
/** Every canvas shows all of these, so a line that adds only one of them to another line says nothing new. */
const onCanvas = [...Object.values(devices).flatMap(({ title, choice }) => [choice, title]), '標準', '深色', '最大字級']
  .sort((a, b) => b.length - a.length)

/** Two lines of a page repeat each other when they have the same name, the same words or the same picture. */
function checkSidebar() {
  for (const page of Object.values(Object.groupBy(lines, ({ title }) => title))) {
    const seen = new Map()
    for (const { id, title, name } of page) {
      const question = onCanvas.reduce((text, one) => text.replaceAll(one, ''), name).replace(/[\s\p{P}\p{S}]/gu, '')
      if (!question) problems.push(`${id}: 「${name}」 is no line of its own, because the canvas of the others shows it`)
      const { start, nodes } = recordings.find(({ story }) => story === id)?.graph ?? {}
      for (const [what, answer] of [['name', question], ['words', nodes?.[start].detail], ['picture', recorded[id]?.screens[start]?.version]]) {
        if (!answer) continue
        if (seen.has(answer)) problems.push(`${id}: 「${name}」 in ${title} repeats 「${seen.get(answer)}」, with the same ${what}`)
        else seen.set(answer, name)
      }
    }
  }
  const start = lines.filter(({ title }) => title.startsWith('開始/')).map(({ name }) => name)
  expect(start.length <= 4, `開始 has ${start.length} lines, and four are enough: ${start.join('、')}`)
}

/** Where the links of each page lead. */
const leads = new Map()
/** Everything is a line of the sidebar, or a device in the switch of one, or a page leads to it. */
function checkReachable() {
  const reached = new Set(lines.map(({ id }) => id))
  // A set also gives what is added to it on the way.
  for (const id of reached) {
    for (const next of leads.get(id) ?? []) reached.add(next)
    for (const { story, line } of [...recordings, ...allOfLibrary]) if (line === id) reached.add(story)
  }
  for (const one of stories) expect(reached.has(one.id) || isOther(one), `${one.id}: neither the sidebar nor a page leads to it`)
}

/**
 * What the page of a component has to show as it is written: each `\` in its code, which Markdown takes away and people copy,
 * and the words of a table, also those behind a proof.
 */
const written = specs ? [
  ...specifications(),
  { name: faultSet, text: components.find(({ component }) => component === faultSet).examples.flatMap(Object.values).filter((one) => typeof one === 'string').join('\n') },
] : []
const saysOf = new Map(written.map(({ name, text }) => [aboutStoryId(name), [
  ...[...text.matchAll(/(`+)[^`]+\1/g)].flatMap(([code]) => code.match(/\\[^\s`|]+/g) ?? []),
  ...(text.match(/^\|.*/gm) ?? []).flatMap((row) => row.replace(/`[^`]*`|(?:實測|測試|畫面)：[\w、-]*/g, ' ').match(/[^\s|[\]()*（）；、。]{6,}/g) ?? [])
    .filter((words) => /\p{Script=Han}/u.test(words) && !words.includes('iosfaults-')),
]]))

const known = new Set(stories.map(({ id }) => id))
async function checkText({ id }, page) {
  await show(page, id)
  const isThere = await page.locator('main h1').waitFor({ timeout: patience }).then(() => true, () => false)
  if (!isThere) problems.push(`${id}: the page does not appear`)
  for (const address of await page.locator('a[href*="?path="]').evaluateAll((links) => links.map(({ href }) => href))) {
    const [, target] = /path=\/story\/(.+)$/.exec(address) ?? []
    expect(known.has(target), `${id}: the link to ${target ?? address} leads nowhere`)
    leads.set(id, [...leads.get(id) ?? [], target])
  }
  const text = await page.locator('main').textContent()
  for (const words of saysOf.get(id) ?? []) expect(text.includes(words), `${id}: does not show ${words} as it is written`)
  // In the table of needs every name is a link, unless nothing has that name any more. What iOS has is not in the library.
  if (id === 'ios-needs--all') {
    for (const name of await page.locator('main :not(a) > code:not(#native *)').allInnerTexts()) problems.push(`${id}: there is no ${name}`)
    for (const { component } of components.filter((one) => !isSet(one.component))) {
      const own = aboutStoryId(component).replace(/about$/, '')
      expect(leads.get(id)?.some((story) => story.startsWith(own)), `${id}: nothing that somebody wants to do leads to ${component}`)
    }
  }
  // Only the pictures that a reader scrolls to are loaded.
  const broken = await page.locator('main img').evaluateAll((images) => Promise.all(images.map((image) => {
    image.loading = 'eager'
    return image.decode().then(() => '', () => image.src)
  })))
  for (const image of broken.filter(Boolean)) problems.push(`${id}: the picture ${image} does not load`)
  await page.setViewportSize(phone)
  // A drawing takes its new width a moment after the page. A page that is really too wide stays so, and is found below.
  await page.waitForFunction(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth + 1, undefined, { timeout: 5_000 }).catch(() => {})
  const wide = await page.locator('html, main *').evaluateAll((all) => all
    .filter((one) => one.scrollWidth > one.clientWidth + 1
      && (one === document.documentElement || ['auto', 'scroll'].includes(getComputedStyle(one).overflowX)))
    .map((one) => one.innerText.trim().slice(0, 40)))
  for (const text of wide) problems.push(`${id}: wider than a phone: ${text}`)
  await page.setViewportSize(desk)
}

/** From the start page to a component, inside Storybook. */
async function checkLink() {
  const page = await open('ios-start--overview', base)
  const link = page.frameLocator('#storybook-preview-iframe').locator('main a[href*="--about"]').first()
  const target = /path=(.+)$/.exec(await link.getAttribute('href'))[1]
  await link.click()
  await page.waitForURL((address) => address.searchParams.get('path') === target, { timeout: 10_000 })
    .catch(() => problems.push(`ios-start--overview: a click on a component does not open ${target}`))
  await page.close()
}

const missing = recordings.filter(({ story }) => !recorded[story])
const lineOf = (story) => Object.keys(library.pictures).find((one) => Object.values(devices).some(({ suffix }) => suffix && one + suffix === story)) ?? story
/** The components of the library in the Storybook of a product. */
const allOfLibrary = Object.entries(library?.pictures ?? {}).map(([story, { screens }]) => (
  { name: story, story, component: story.split('--')[0], line: lineOf(story), device: Object.keys(devices).find((one) => lineOf(story) + devices[one].suffix === story), graph: { start: Object.keys(screens)[0], nodes: screens } }))
const ofLibrary = process.argv.includes('--library') ? allOfLibrary : allOfLibrary.filter(({ component }) => component === allOfLibrary[0].component)
const present = [...recordings.filter(({ story }) => recorded[story]), ...ofLibrary]
const isFlow = ({ component }) => !component
const isFirst = (one, index) => !one.isProof && present.findIndex((other) => other.component === one.component && !other.isProof) === index
const closely = present.filter((one, index) => isFlow(one) || isFirst(one, index))
const isOther = ({ id }) => allOfLibrary.some(({ story, component }) => (story === id || `${component}--about` === id) && !ofLibrary.some((one) => one.component === component))
const texts = stories.filter((one) => !isOther(one) && (one.id.endsWith('--about') || ![...recordings, ...ofLibrary].some(({ story }) => story === one.id)))
/** All flows, and one example: they all have the same switch. */
const some = (all) => [...all.filter(([one]) => isFlow(one)), ...all.filter(([one]) => !isFlow(one)).slice(0, 1)]
const byLine = (all) => Object.values(Object.groupBy(all, ({ line }) => line))
const switches = some(byLine(present).filter(({ length }) => length > 1))
const waiting = some(byLine(recordings).filter((boards) => boards.every((one) => missing.includes(one))))
const inStorybook = closely.map((one) => (page) => checkDevMode(one, page))
const alone = [
  ...present.filter((one) => !closely.includes(one)).map((one) => (page) => checkAlone(one, page)),
  ...texts.map((one) => (page) => checkText(one, page)),
  ...waiting.map(([one]) => (page) => checkWaiting(one, page)),
  ...present.filter(isFlow).map((one) => () => checkPrototype(one)),
  ...switches.map((boards) => () => checkSwitch(boards)),
  ...(library ? [] : [checkLink]),
]

const isOnlyPages = process.argv.includes('--pages')
if (isOnlyPages) {
  inStorybook.length = 0
  alone.splice(0, alone.length, ...texts.map((one) => (page) => checkText(one, page)))
}

const first = stories[0].id
async function work(jobs, address) {
  const page = await open(first, address)
  await (address.includes('iframe.html') ? page : page.frameLocator('#storybook-preview-iframe'))
    .locator('main h1').waitFor({ timeout: patience })
  for (let next = jobs.shift(); next; next = jobs.shift()) await next(page)
  await page.close()
}

try {
  // A few pages at a time: with all of them open the slowest would time out for no fault of its own.
  await Promise.all(Array.from({ length: Math.max(4, cpus().length) }, async () => {
    await work(inStorybook, `${base}?path=/story/${first}`)
    await work(alone, single(first))
  }))
  checkSidebar()
  checkReachable()
  if (!isOnlyPages) present.forEach(checkChoosable)
} finally {
  await browser.close()
  server?.close()
}
console.log(`${isOnlyPages ? 0 : present.length} canvases, ${clicks} clicks in Dev Mode, ${texts.length} pages of text, ${lines.length} lines in the sidebar`)
reportMissing(missing)
if (problems.length > 0) console.error([...new Set(problems)].join('\n'))
if (problems.length > 0 || (needsAll && missing.length > 0)) process.exitCode = 1
