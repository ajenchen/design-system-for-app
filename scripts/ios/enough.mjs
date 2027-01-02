// As few examples as show everything, as a part of `npm run ios:clean`. An example is too much on a device when others show
// every look of it there: what it calls and with which arguments, our parts, what is in what, selected or not enabled, and the
// words that the specification gives. Other words are no look. Only pages of its component stand in for a page of the catalog.
// Never too much is what iOS does, the repair of it and a step of a flow, and what a specification, a measure, a pair, a test or
// a comment names. What is only proof and named by nobody always is. The last one is judged first, so what is new needs a reason, and the same recordings give the same answer.
import assert from 'node:assert/strict'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { devices, faultSet } from '../../apps/template/src/ios/graph.ts'
import { codeOf, components, recordings } from './definitions.mjs'
import { filesOfGit, readJson, root, specifications } from './project.mjs'
import { exampleWith, plan } from './states.mjs'

const folder = process.env.IOS_RECORDINGS ?? join(root, 'build/recordings')
const withoutWords = (code) => code.replace(/"[^"]*[^\w."][^"]*"/g, '')

/** What begins a line of SwiftUI, as `Slider`, `Slider step`, `.pickerStyle .wheel` and `footer`, but not the data of the page. */
const callsIn = (code) => [...code.matchAll(/^\s*(?:\} )?(\.?\w+)(?:\(((?:[^()]|\((?:[^()]|\([^()]*\))*\))*)\)|:? \{)/gm)].filter(([, name]) => !code.includes(`struct ${name}:`))
  .flatMap(([, name, given = '']) => [name, ...[...withoutWords(given).replace(/\((?:[^()]|\([^()]*\))*\)/g, '').matchAll(/\w+(?=:)|(?<!\w)\.\w+/g)].map(([one]) => `${name} ${one}`)])

/** What a specification gives: its headings, what is in a table and what is in 「」. */
const wordsIn = (text) => new Set([...text.matchAll(/「([^「」]+)」|(?<=\|) *(?:\d+\. )?([^|\n]*[^|\s]) *(?=\|)|^#+ (?:\d+\. )?(.+)/gm)].map((found) => found.slice(1).find(Boolean)))

/** The words of the specification that an example says itself. So a recording that is older than the example changes nothing. */
const saidIn = (code, component, words) => [...code.matchAll(/"([^"]+)"/g)].filter(([, label]) => words?.has(label)).map(([, label]) => `${component} ${label}`)

function looksOf({ system, own = [] }, component, device, words) {
  const looks = new Set(own.map(({ facts: { name, usage = '' } }) => (name.startsWith(component) ? withoutWords(usage) : name)))
  const visit = ({ type, label, isSelected, isEnabled, children = [] }, place) => {
    if (type !== 'Other') looks.add([device, place, type, isSelected, isEnabled].join(' '))
    if (words?.has(label)) looks.add(`${component} ${label}`)
    for (const child of children) visit(child, type === 'Other' ? place : type)
  }
  if (system) visit(system)
  return looks
}

/** `tag-status`, the short `status` in a file about Tag or with `"Tag/` in it, and an example with its title in the specification. */
function named(words) {
  const names = new Set(components.flatMap(({ component, examples }) => examples.filter(({ title }) => words.get(component)?.has(title)).map(({ id }) => `${component.toLowerCase()}-${id}`)))
  for (const file of filesOfGit('Sources', 'Catalog').filter((one) => /\.(?:md|swift|pairs\.json|measures\.json)$/.test(one))) {
    const text = readFileSync(join(root, file), 'utf8')
    for (const [name] of text.matchAll(/[a-z]\w*(?:-\w+)+/g)) names.add(name)
    for (const [, set] of `"${basename(file).replace('.', '/')}${text}`.matchAll(/"([A-Z]\w+)\//g)) for (const [, id] of text.matchAll(/["`/]([a-z][\w-]*)["`]/g)) names.add(`${set.toLowerCase()}-${id}`)
  }
  return names
}

function pages() {
  const words = new Map(specifications().map(({ name, text }) => [name, wordsIn(text)]))
  const [names, taken] = [named(words), plan()]
  for (const states of Object.values(exampleWith)) for (const [component, id] of Object.entries(states)) names.add(`${component.toLowerCase()}-${id}`)
  return recordings.filter(({ name }) => existsSync(join(folder, name))).map(({ name, page, device, flow, component = basename(page), line, story, isProof, isOfIOS }) => {
    const isOurs = !isOfIOS && !flow && component !== faultSet
    // What the recorder takes itself can come from any page of the component on that device, but it needs one.
    const states = recordings.some((one) => one.device === device && one.component === component && taken[one.name]) ? [`${component} ${device}`] : []
    const pictures = readdirSync(join(folder, name)).filter((file) => file.endsWith('.json') && file !== 'recording.json').sort().map((file) => {
      const state = basename(file, '.json')
      const isMore = !['standard', 'dark', 'largest'].includes(state)
      const looks = looksOf(readJson(join(folder, name, file)), component, device, words.get(component))
      // A component needs one picture of each state on each device. One that the recorder takes itself it takes of another example.
      if (isMore) looks.add(`${component} ${device} ${state}`)
      return { name: `${name}/${state}`, component, looks, isTaken: taken[name]?.includes(state), isFree: isOurs && (isMore || (state === 'dark' && line !== story)) && !names.has(`${name}/${state}`) }
    })
    const looks = new Set([...states, ...(isOurs ? [...callsIn(codeOf(page)).map((one) => `${device} ${one}`), ...saidIn(codeOf(page), component, words.get(component))] : []), ...pictures.flatMap((one) => (one.isTaken ? [] : [...one.looks]))])
    const isNeeded = names.has(name) || names.has(page) || /-(?:near-end|longest|above-tabs)$/.test(page)
    return { name, component, pictures, looks, isFree: isOurs && !isNeeded, isListed: !isProof && line === story, isUnknown: isProof && !isNeeded && !Object.values(devices).some(({ suffix }) => names.has(page + suffix)) }
  })
}

/** What others show too, and which: the one that shows most, then the one that shows most of what is left. What is only proof has to be named. */
function needless(all) {
  const left = new Set(all)
  return all.filter(({ isFree, isUnknown }) => isFree || isUnknown).reverse().flatMap((one) => {
    left.delete(one)
    if (one.isUnknown) return [`${one.name}｜沒有人說它證明什麼`]
    const [others, where] = [[...left].filter(({ component }) => !one.isListed || component === one.component), []]
    for (let { looks } = one; looks.size > 0; looks = looks.difference(where.at(-1).looks)) {
      const [, best] = others.map((other) => [other.looks.intersection(looks).size, other]).reduce((a, b) => (b[0] > a[0] ? b : a), [0])
      if (!best) return left.add(one) && []
      where.push(best)
    }
    return [`${one.name}｜樣子都在 ${where.map(({ name }) => name).join('、')}`]
  })
}

export const check = () => ({ '多餘的範例，併進後面那幾個': existsSync(folder) ? needless(pages()) : [] })
/** What takes longest: it is worth a look whether all of it needs a screen. What is named in the sources is what it proves. */
function slowest(taken, texts) {
  const namedIn = (name) => texts.filter((text) => RegExp(`(?<![\\w-])${name}(?![a-z])`).test(text)).length
  return Object.entries(taken).filter(([, { seconds }]) => seconds > 120).sort(([, a], [, b]) => b.seconds - a.seconds)
    .map(([name, { seconds, tests }]) => `${name}｜${Math.round(seconds)} 秒，${Object.keys(tests ?? {}).length} 支測試、${namedIn(name.replace(/-(?:ipad|duo.*)$/, ''))} 份規格和實測用到`)
}
const timesOf = () => slowest(readJson(join(folder, 'sources.json')), filesOfGit('Sources').filter((one) => /\.(?:md|json)$/.test(one)).map((one) => readFileSync(join(root, one), 'utf8')))

export const notes = ({ isRelease }) => ({
  ...(existsSync(join(folder, 'sources.json')) ? { '錄超過 120 秒，想一想能不能不開畫面量': timesOf() } : {}),
  ...(isRelease && existsSync(folder) ? { 錄影程式自動加拍的圖: [`${needless(pages().flatMap(({ pictures }) => pictures)).length} 張，別的圖都看得到`] } : {}),
})

export function selftest() {
  const page = (name, { code = 'Tag("可借用", hue: .green)', label = '可借用', place = 'Cell', isSelected, ...more } = {}) => ({
    name, component: 'Tag', isFree: true, isListed: true, ...more, looks: new Set([...callsIn(code), ...looksOf({ system: { type: place, children: [{ type: 'Text', label, isSelected }] } }, 'Tag', 'iphone', wordsIn('| 逾期 | 紅 |'))]),
  })
  const own = [{ code: 'Tag("可借用", hue: .red)' }, { code: 'Tag("可借用", size: .green)' }, { label: '逾期' }, { place: 'Alert' }, { isSelected: true }, { isFree: false }, { component: 'Badge' }]
  assert.deepEqual(needless([page('tag-one', { isFree: false, isUnknown: true })]), ['tag-one｜沒有人說它證明什麼'])
  assert.deepEqual(saidIn('Text("無").tag(0)\nText("三腳架")', 'Tag', new Set(['無'])), ['Tag 無'])
  const red = (change) => needless([page('tag-one', { isFree: false }), page('tag-two', change)]).join()
  assert.deepEqual([red({ code: 'Tag("借出中", hue: .green)', label: '借出中' }), ...own.map(red)], ['tag-two｜樣子都在 tag-one', ...own.map(() => '')])
  assert.deepEqual(slowest({ 'tag-one-ipad': { seconds: 121, tests: { a: 1 } }, 'tag-two': { seconds: 120 } }, ['`tag-one`', '`tag-one-walk`', 'tag-onere']), ['tag-one-ipad｜121 秒，1 支測試、2 份規格和實測用到'])
  return `自我檢查：只有字不一樣的範例說多餘，也說在哪一個看得到；${own.length} 種不一樣的都留著`
}
