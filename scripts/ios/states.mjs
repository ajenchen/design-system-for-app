#!/usr/bin/env node
// Which states every component of ours has to be seen in, and which of them nobody has recorded. A state is wrong without
// anybody seeing it when it shows only after scrolling, typing or turning: the segments stood 10 above the list, and on the
// edge of the bar as soon as somebody scrolled.
//
//   node scripts/ios/states.mjs [component …] [--recordings=folder]     what is missing (default: build/recordings)
//   node scripts/ios/states.mjs --all                                   also what shows each state that is there
//   node scripts/ios/states.mjs --plan                                  which pictures the recorder takes itself, as JSON
//   node scripts/ios/states.mjs --release                               fails when one is missing: before a release
//   node scripts/ios/states.mjs --selftest                              checks that it finds a missing one of each kind
//
// What a component does is read from its code, so a component that starts to pin, to float or to take text is asked for
// the pictures of that at once. What iOS draws alone has no state of ours. The recorder scrolls, types and turns by itself
// in an example that exists; only the longest text (`longest`), the place above a tab bar (`above-tabs`) and what opens at
// the end of a page (`near-end`) need an example that shows them. A state that cannot be there stands in the specification with
// its reason: 「不用錄「最長的字」：…」.
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { devices, devicesOf, exampleName, productName } from '../../apps/template/src/ios/graph.ts'
import { flat, isMirrored } from './boxes.mjs'
import { codeOf, components, products, recordings } from './definitions.mjs'
import { besideComponents, build, definitions, readJson, scheme, specs } from './project.mjs'

/** Before a release every state has a picture. Until then what has none is listed. */
const isRelease = process.argv.includes('--release')

const isOfIOS = ({ id }) => /(?:^|-)ios(?:-|$)/.test(id)

/** What a component does, and how its code says it. */
const traits = {
  pins: /\.safeArea(?:Bar|Inset)\(|\b(?:barAboveList|segmentedBar|filterBar)\b/,
  floats: /\.onFloatingPlaceChange\b|\bCommentComposer\(/,
  types: /\b(?:TextField|TextEditor|SecureField|RichTextEditor|TextFieldRow|NumberFieldRow|NameField|CommentComposer)\(|\.searchable\(/,
  /** Something of ours in the title or the toolbar. On iPhone both go away while somebody searches. */
  titles: /\.toolbar\s*[({]|\bToolbarItem|\.navigationSubtitle\(/,
  searches: /\.searchable\(/,
  // It opens where it stands. A menu and a popover look for room themselves.
  expands: /\bDisclosureGroup\(|\.datePickerStyle\(\.(?:graphical|wheel)\)/,
  // It asks how wide something is.
  spans: /\.(?:page|column)Margins\(|SizeClass\b|\bcontainerRelativeFrame\b|\bGeometryReader\b|\bonGeometryChange\b|\bViewThatFits\b|\bhasBarsAtSide\b|\bNavigationSplitView\b/,
  // A name or a value that somebody else writes.
  says: /public (?:func|init)\b[^{]*:\s*(?:@\w+ )*(?:some |any )?(?:String|StringProtocol|LocalizedStringKey|LocalizedStringResource|Text|AttributedString)\b/,
  // It asks on what ground it stands. In an open row that is the colour of the app.
  colours: /\bTintUnderlay\b|\bbackgroundProminence\b/,
  // A list in which people choose rows, and one whose rows stand from the top, with the circles beside the picture.
  chooses: /\bEditListButton\b/,
  fromTop: /\.rows\(\.fromTop\)/,
  // It places things beside each other. In a row of iOS, iOS does.
  places: /\b(?:HStack|ZStack|Grid|RowStack|UIViewRepresentable|Path)\b|: (?:\w+, )*Layout\b|\.(?:offset|position)\(|\.overlay\(alignment/,
}

/** How far every list on the screen is scrolled, in percent. iOS says it of the scroll bar. */
const scrolledBy = ({ all, screen }) => all.filter(({ label, frame }) => /^垂直捲軸/.test(label ?? '') && frame[3] > screen[3] / 3)
  .map(({ value }) => parseInt(value, 10))
const isWide = ({ screen: [, , width, height] }) => width > height
const widthOf = (text, size) => [...text].reduce((sum, letter) => sum + (letter > '\u2e80' ? 1 : 0.5), 0) * size
const isTooLong = ({ type, value = '', frame }) => ['TextField', 'TextEditor', 'SearchField', 'SecureField'].includes(type)
  && (value.includes('\n') || widthOf(value, 17) > frame[2])
const isStandard = ({ id }) => !/^(?:dark|largest|accessibility)/.test(id)

/** Whether words are cut or go on in the next line: if all of it were one line, its letters would be too wide for it. */
const isLong = ({ label = '', frame: [, , width, height] }) => width > 0 && widthOf(label, height / 1.3) > width * 1.15
/** Long words in the component itself, or anywhere on the page that is there for them. What else is long is not theirs. */
function hasLongWords({ name, own, all }, names) {
  const theirs = own.filter(({ facts }) => names.includes(facts.name)).map(({ frame }) => frame)
  const isTheirs = ({ frame: [x, y, width, height] }) => /-longest(?:-|$)/.test(name)
    || theirs.some(([left, top, wide, high]) => x > left - 1 && y > top - 1 && x + width < left + wide + 1 && y + height < top + high + 1)
  return own.filter(({ facts }) => facts.name === 'Text').map(({ facts, frame }) => ({ type: 'Text', label: facts.label, frame })).concat(all)
    .some((one) => isTheirs(one) && (isTooLong(one) || (one.type === 'Text' && isLong(one))))
}

/**
 * The states: who has them (`of` names the traits of which one is enough, `all` those that have to come together; without
 * them everybody), whether a page of anybody will do, how a recorded screen shows that it is one, and on which device the recorder makes it itself. `take` is
 * what it does and the name of the picture.
 */
const states = {
  // A page that one short drag brings to its end has nothing between: `equipment-loan-borrow`.
  scrolled: { title: '捲到一半', of: ['pins', 'floats'], on: 'iphone', take: 'scrolled', isIn: (one) => scrolledBy(one).some((by) => by > 0 && (by < 100 || one.id === 'scrolled')) },
  end: { title: '捲到底', of: ['pins', 'floats'], on: 'iphone', take: 'end', isIn: (one) => scrolledBy(one).some((by) => by === 100) },
  typing: {
    title: '鍵盤開著，字比欄位長', of: ['types', 'floats'], on: 'iphone', take: 'typing',
    isIn: ({ all }) => all.some(({ type, frame }) => type === 'Keyboard' && frame[3] > 0) && all.some(isTooLong),
  },
  searching: {
    title: '搜尋進行中', all: ['titles', 'searches'], on: 'iphone', take: 'searching',
    isIn: ({ all }) => all.some(({ type, frame }) => type === 'Keyboard' && frame[3] > 0) && all.some(({ type, value }) => type === 'SearchField' && value),
  },
  opened: { title: '打開靠近底部的東西', of: ['expands'], isIn: ({ name }) => /-near-end(?:-|$)/.test(name) },
  tabs: {
    title: '在分頁列上面', of: ['floats'], isAnywhere: true,
    isIn: ({ all }) => all.some(({ type, frame }) => type === 'TabBar' && frame[3] > 0),
  },
  // Before anything was touched. A row that a tap opens was right, and one that was open from the start was not.
  open: {
    title: '一開始就開著的列', of: ['colours'], isAnywhere: true,
    isIn: ({ id, screen, all }) => id === 'standard' && screen[2] >= 600 && all.some(({ type, isSelected }) => type === 'Cell' && isSelected),
  },
  landscape: { title: 'iPhone 橫放', of: ['spans', 'pins'], on: 'iphone', take: 'landscape', isIn: (one) => one.device === 'iphone' && isWide(one) },
  'landscape-ipad': { title: 'iPad 橫放', of: ['spans', 'pins'], on: 'ipad', take: 'landscape', isIn: (one) => one.device === 'ipad' && isWide(one) },
  // iOS makes the ground of an open row anew when the iPad is turned. In a row from the top it was taken for a circle and
  // stood above the row: look.mjs.
  'open-turned': {
    title: '開著的列，iPad 轉成橫的', all: ['chooses', 'fromTop'], on: 'ipad', take: 'landscape',
    isIn: (one) => one.device === 'ipad' && isWide(one) && one.all.some(({ type, isSelected }) => type === 'Cell' && isSelected),
  },
  'narrow-ipad': { title: 'iPad 的窄視窗', of: ['spans', 'pins'], on: 'ipad', take: 'narrow', isIn: ({ device, screen }) => device === 'ipad' && screen[2] < 600 },
  long: { title: '最長的字', of: ['says'], isIn: (one, names) => isStandard(one) && hasLongWords(one, names) },
  largest: { title: '最大字級', isIn: ({ id }) => id.startsWith('largest') },
  accessibility: { title: '第一級輔助使用字級', on: 'iphone', take: 'accessibility', isIn: ({ id }) => id.startsWith('accessibility') },
  mirrored: { title: '從右到左', of: ['places'], on: 'iphone', take: 'mirrored', isIn: ({ id, name }) => isMirrored(name, id) },
}

const withoutComments = (code) => code.replace(/^\s*\/\/.*$/gm, '').replace(/\s\/\/ .*$/gm, '')
const swiftIn = (folder) => existsSync(folder)
  ? readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.swift')).map((file) => withoutComments(readFileSync(join(folder, file), 'utf8'))).join('\n')
  : ''

/** 「不用錄「最長的字」：…」 in a specification: a state that cannot be there, and why. */
const withoutPicture = (spec) => [...spec.matchAll(/不用錄「([^」]+)」：\s*[^\s]/g)].map(([, title]) => title)

const specOf = (name) => {
  const file = join(specs, name, `${name}.spec.md`)
  return existsSync(file) ? readFileSync(file, 'utf8') : ''
}

/** Every component with code of ours and every product: its name, its recordings and what it does. */
function units() {
  const ours = !specs ? [] : components.map((set) => ({
    name: set.component, examples: set.examples, code: swiftIn(join(specs, set.component)),
    recordings: recordings.filter((one) => one.component === set.component), without: withoutPicture(specOf(set.component)),
  }))
  const folders = [...new Set(products.map(({ file }) => dirname(file)))]
  const apps = folders.map((folder) => {
    const flows = products.filter(({ file }) => dirname(file) === folder)
    return {
      name: basename(folder), isProduct: true, flows, code: swiftIn(folder),
      recordings: recordings.filter(({ name }) => flows.some((flow) => name === flow.name || name.startsWith(`${flow.name}-`))),
    }
  })
  return [...ours, ...apps].filter(({ code }) => code)
}

const has = (code, wanted) => wanted.some((trait) => traits[trait].test(code))
const codeOfExample = ({ name }, { id }) => withoutComments(codeOf(`${name.toLowerCase()}-${id}`))
/** The examples decide whether something of ours stands on a page with a search. */
const hasAll = (unit, wanted) => has(unit.code, wanted.slice(0, 1)) && (has(unit.code, wanted.slice(1))
  || (unit.examples ?? []).some((one) => !isOfIOS(one) && has(codeOfExample(unit, one), wanted.slice(1))))
/** What the components do right everywhere is only asked of a product where a page of it can break it. */
function statesOf(unit) {
  const { code, isProduct, without = [] } = unit
  return Object.entries(states).filter(([id, { title, of, all }]) => {
    if (without.includes(title)) return false
    if (all) return hasAll(unit, all)
    if (!isProduct) return !of || has(code, of)
    return ['pins', 'floats', 'spans'].some((trait) => of?.includes(trait) && traits[trait].test(code))
      && (id !== 'tabs' || /\bTabView\b/.test(code))
  })
}

/** Reasons in a specification for a state that nobody asks it for. */
const needlessIn = (unit) => (unit.without ?? []).filter((title) => !statesOf({ ...unit, without: [] }).some(([, state]) => state.title === title))

// ── What the recorder takes ────────────────────────────────────────────────────────────────────────────────────────────

const isOpened = ({ tap, press, swipe, pull }) => Boolean(tap || press || swipe || pull)

const withText = new RegExp(`\\btext: \\$|${traits.types.source}`)
/**
 * Where the code does not say which example can show a state: that it has a field, or that it is longer than the screen. The
 * recorder fails without a field, and a page that does not scroll is missed here.
 */
export const exampleWith = { typing: { FilterEditor: 'typing' }, scrolled: { Comment: 'composer', FilterBar: 'scrolled', Welcome: 'longest' } }

/**
 * One example for each arrangement: as few as together use everything of the component that all of them use. What another
 * page arranges in the same way looks the same there, and with the largest text and in the dark every example is recorded.
 * A picture that somebody compares with one of iOS stays.
 */
function oneForEach(code, examples, codeOfOne, isCompared = () => false) {
  const names = new Set([...code.matchAll(/\b(?:struct|class|enum|func)\s+(\w+)/g)].map(([, name]) => name))
  const uses = new Map(examples.map((one) => [one, new Set((codeOfOne(one).match(/\w+/g) ?? []).filter((word) => names.has(word)))]))
  const kept = examples.filter(isCompared)
  const left = new Set([...uses.values()].flatMap((words) => [...words]))
  const keep = (one) => uses.get(one).forEach((word) => left.delete(word))
  kept.forEach(keep)
  while (examples.length > 0 && (left.size > 0 || kept.length === 0)) {
    const size = (one) => uses.get(one).intersection(left).size
    const next = examples.reduce((best, one) => (size(one) > size(best) ? one : best))
    kept.push(next)
    keep(next)
  }
  return examples.filter((one) => kept.includes(one))
}

const compared = new Set(!specs ? [] : [
  ...besideComponents('.pairs.json').flatMap(([, file]) => readFileSync(file, 'utf8').match(/(?<=")[\w-]+\/\w+(?=")/g) ?? []),
  ...besideComponents('.measures.json').flatMap(([, file]) => readJson(file).measures.map(({ ours }) => `${ours.example}/${ours.screen}`)),
])

/**
 * The examples in which a state is recorded: one for each arrangement of those whose own code does what the state is about,
 * and one when none does, because then the component does it everywhere. Turning and scrolling close what a tap has opened.
 */
function examplesFor(unit, { of, all, on, take }) {
  const { examples } = unit
  // A tap may have opened the search itself.
  const searches = (one) => take === 'searching' && has(codeOfExample(unit, one), ['searches'])
  // Whether an example is public (`proof`) is no question here, or a mark in the definitions would make a recording out of date.
  const usable = examples.filter((one) => !isOfIOS(one) && devicesOf(one).includes(on) && (take === 'typing' || !isOpened(one) || searches(one)))
  const few = (some) => oneForEach(unit.code, some, (one) => codeOfExample(unit, one), ({ id }) => compared.has(`${exampleName(unit.name, id, on)}/${take}`))
  if (all) {
    const searching = usable.filter((one) => has(codeOfExample(unit, one), all.slice(1)))
    return searching.length > 0 ? few(searching) : usable.slice(0, 1)
  }
  if (!of) return few(usable)
  if (take === 'mirrored') return usable.slice(0, 1)
  // A field is the same everywhere, what lies around it is not.
  const doing = usable.filter((one) => has(codeOfExample(unit, one), take === 'typing' ? ['floats'] : of))
  const long = ['scrolled', 'end'].includes(take) && usable.find(({ id }) => id === exampleWith.scrolled[unit.name])
  if (long) return [long]
  if (doing.length > 0) return few(doing)
  const withField = take === 'typing' ? usable.filter((one) => exampleWith.typing[unit.name] === one.id || withText.test(codeOfExample(unit, one))) : []
  return (withField.length > 0 ? withField : usable).slice(0, 1)
}

/**
 * Whether a flow starts on the first page of its product, where the search is, and not on the page of one thing. An app
 * opens that page without a name. The catalog has several products, so there it has the name of its product, and what
 * comes after a slash is another page.
 */
const isFirstPage = (start, isInCatalog = Boolean(specs)) => (isInCatalog ? !start.includes('/') : start === '')

/** The first flow of each first screen: the flows of a product often begin with the same one. */
function flowsFor({ flows }, { on, take }) {
  if (take === 'typing') return []
  const tests = swiftIn(join(dirname(definitions), `${scheme}UITests`))
  const starts = new Map([...tests.matchAll(/\.flow\(\s*"([^"]+)"(?:,\s*product:\s*"([^"]+)")?/g)].map(([, flow, start = '']) => [flow, start]))
  const seen = new Set()
  return flows.filter(({ name, flow }) => {
    const start = starts.get(name)
    if (start === undefined || seen.has(start) || !devicesOf(flow).includes(on)) return false
    if (take === 'searching' && !isFirstPage(start)) return false
    seen.add(start)
    return true
  })
}

/** For each recording the pictures that the recorder takes itself, besides those of its steps and settings. */
export function plan() {
  const taken = {}
  for (const unit of units()) {
    for (const [, state] of statesOf(unit).filter(([, { take }]) => take)) {
      const names = unit.isProduct
        ? flowsFor(unit, state).map(({ name }) => productName(name, state.on))
        : examplesFor(unit, state).map(({ id }) => exampleName(unit.name, id, state.on))
      for (const name of names) (taken[name] ??= []).push(state.take)
    }
  }
  return taken
}

// ── What is there ──────────────────────────────────────────────────────────────────────────────────────────────────────

const deviceOf = (name) => Object.keys(devices).filter((device) => name.endsWith(devices[device].suffix)).sort((a, b) => devices[b].suffix.length - devices[a].suffix.length)[0]
function screensOf({ name }, folder) {
  const path = join(folder, name)
  if (!existsSync(path)) return []
  return readdirSync(path).filter((file) => file.endsWith('.json') && file !== 'recording.json').flatMap((file) => {
    const recording = JSON.parse(readFileSync(join(path, file), 'utf8'))
    if (!recording.system) return []
    return [{ name, device: deviceOf(name), id: basename(file, '.json'), screen: recording.screen, own: recording.own ?? [], all: flat(recording.system) }]
  })
}

/** The names under which a component reports itself: `.spec("CommentComposer", …)`. */
const reportedBy = (code) => [...code.matchAll(/\.spec\(\s*"(\w+)"/g)].map(([, name]) => name)

function find(unit, screens, planned) {
  const own = screens.filter(({ name }) => unit.recordings.some((one) => one.name === name))
  const names = reportedBy(unit.code)
  return statesOf(unit).map(([id, state]) => {
    // Which page has a tab bar or an open row is not the business of a component, so any page with both will do.
    const pages = state.isAnywhere ? screens.filter((one) => one.own.some(({ facts }) => names.includes(facts.name))) : own
    const shown = pages.find((one) => state.isIn(one, names))
    const from = Object.entries(planned).filter(([name, taken]) => deviceOf(name) === state.on && taken.includes(state.take)
      && unit.recordings.some((one) => one.name === name)).map(([name]) => name)
    return { id, title: state.title, shown: shown && `${shown.name}/${shown.id}`, from, isTaken: Boolean(state.take) }
  })
}

/** What to do about a state that nobody has recorded. */
function says({ title, from, isTaken }) {
  if (!isTaken) return `${title}（要有一個範例）`
  return from.length > 0 ? title : `${title}（沒有一個範例能錄）`
}

const look = (folder, isWanted) => {
  const [planned, screens] = [plan(), recordings.flatMap((one) => screensOf(one, folder))]
  return units().filter(({ name }) => isWanted(name)).map((unit) => ({ name: unit.name, states: find(unit, screens, planned), needless: needlessIn(unit) }))
}
const missingLine = ({ name, states, needless }) => [
  [states.filter(({ shown }) => !shown).map(says), '沒有錄：'], [needless, '規格寫不用錄，可是沒有人要看，拿掉：'],
].filter(([list]) => list.length > 0).map(([list, why]) => `${name}｜${why}${list.join('、')}`).join('\n')
/** One line for each component and product, or each of these, with a state that nobody has recorded. */
export const missingStates = (folder, names) => look(folder, (name) => !names || names.includes(name)).map(missingLine).filter(Boolean)

function selftest() {
  const folder = mkdtempSync(join(tmpdir(), 'states-'))
  const screen = (name, id, more) => {
    mkdirSync(join(folder, name), { recursive: true })
    writeFileSync(join(folder, name, `${id}.json`), JSON.stringify({ id, own: [], screen: [0, 0, 402, 874], ...more }))
  }
  const system = (...children) => ({ type: 'Application', frame: [0, 0, 402, 874], children })
  const scrollBar = (value) => ({ type: 'Other', label: '垂直捲軸, 3頁', value, frame: [369, 116, 30, 700] })
  const keyboard = { type: 'Keyboard', frame: [0, 540, 402, 334] }
  const field = (value) => ({ type: 'TextField', value, frame: [40, 480, 200, 22] })
  const pictures = {
    scrolled: [{ system: system(scrollBar('47%')) }, { system: system(scrollBar('0%')) }],
    end: [{ system: system(scrollBar('100%')) }, { system: system(scrollBar('47%')) }],
    typing: [
      { system: system(keyboard, field('週三傍晚借的投影機少了一條電源線')) },
      { system: system(keyboard, field('投影機')) }, { system: system(field('週三傍晚借的投影機少了一條電源線')) },
    ],
    searching: [
      { system: system(keyboard, { type: 'SearchField', value: '投影', frame: [16, 480, 300, 44] }) },
      { system: system({ type: 'SearchField', value: '投影', frame: [16, 480, 300, 44] }) },
    ],
    open: [
      { system: system({ type: 'Cell', isSelected: true, frame: [16, 140, 308, 108] }), screen: [0, 0, 820, 1180] },
      { system: system({ type: 'Cell', frame: [16, 140, 308, 108] }), screen: [0, 0, 820, 1180] },
    ],
    tabs: [{ system: system({ type: 'TabBar', frame: [0, 791, 402, 83] }) }, { system: system() }],
    landscape: [{ system: system(), screen: [0, 0, 874, 402] }, { system: system() }],
    long: [
      { system: system({ type: 'Text', label: '社區活動中心三樓木工教室北側的器材儲藏櫃', frame: [32, 200, 160, 21] }), own: [{ facts: { name: 'Mine' }, frame: [32, 200, 330, 22] }] },
      { system: system({ type: 'Text', label: '社區活動中心三樓木工教室北側的器材儲藏櫃', frame: [32, 200, 160, 21] }), own: [{ facts: { name: 'Other' }, frame: [32, 200, 330, 22] }] },
      { system: system({ type: 'Text', label: '木工教室', frame: [32, 200, 68, 21] }) },
    ],
  }
  let right = 0
  for (const [id, [good, ...bad]] of Object.entries(pictures)) {
    for (const [index, one] of [good, ...bad].entries()) {
      screen(`${id}-${index}`, 'standard', one)
      const [read] = screensOf({ name: `${id}-${index}` }, folder)
      assert.equal(states[id].isIn(read, ['Mine']), index === 0, `${states[id].title}, ${index}`)
      right += 1
    }
  }
  // One short drag was enough for the whole page, which a picture of the end of any page does not say.
  assert.deepEqual(['scrolled', 'end'].map((id) => states.scrolled.isIn({ id, screen: [0, 0, 402, 874], all: [scrollBar('100%')] })), [true, false])
  // Two full lines, and one.
  assert.ok(isLong({ label: '二樓陶藝教室週末進階拉坏工作坊的報名截止時間', frame: [36, 166, 303, 42] }))
  assert.ok(!isLong({ label: '攝影棚的燈光組和三腳架預計取件日', frame: [36, 279, 270, 20] }))
  const pins = { name: 'Bar', code: 'content.safeAreaBar(edge: .top) { bar }' }
  assert.deepEqual(statesOf(pins).map(([id]) => id), ['scrolled', 'end', 'landscape', 'landscape-ipad', 'narrow-ipad', 'largest', 'accessibility'])
  assert.deepEqual(statesOf({ name: 'Plain', code: 'Text(title)' }).map(([id]) => id), ['largest', 'accessibility'])
  const says = { name: 'Name', code: 'public init(_ title: String) {' }
  assert.ok(statesOf(says).some(([id]) => id === 'long'))
  assert.ok(!statesOf({ ...says, without: withoutPicture('不用錄「最長的字」：只有縮寫。') }).some(([id]) => id === 'long'))
  assert.deepEqual(withoutPicture('不用錄「最長的字」：\n'), [])
  assert.deepEqual(needlessIn({ ...says, without: ['最長的字', '捲到底'] }), ['捲到底'])
  const bar = { name: 'Undo', code: '.toolbar { ToolbarItem { button } }' }
  assert.deepEqual(statesOf(bar).map(([id]) => id), ['largest', 'accessibility'])
  assert.ok(statesOf({ ...bar, isProduct: true, code: `${bar.code} .searchable(text: $query)` }).some(([id]) => id === 'searching'))
  assert.deepEqual(statesOf({ name: 'App', isProduct: true, code: 'TextField("", text: $text)' }), [])
  // An app names the page of one thing without a slash, and nobody can search there.
  assert.deepEqual(['', 'detail'].map((start) => isFirstPage(start, false)), [true, false])
  assert.deepEqual(['equipment-loan', 'equipment-loan/detail'].map((start) => isFirstPage(start, true)), [true, false])
  // A mark that an example is only proof changes no recording.
  const marked = (proof) => ({ name: 'Marked', code: says.code, examples: [{ id: 'names', proof }, { id: 'longest' }] })
  assert.deepEqual([true, false].map((proof) => examplesFor(marked(proof), states.accessibility).map(({ id }) => id)), [['names'], ['names']])
  // The same arrangement once, another one too, and what is compared with iOS always.
  const pages = { rows: 'rows()', bar: 'Bar()', both: 'rows() Bar()', other: 'Card()' }
  const each = (isCompared) => oneForEach('struct Bar {} struct Card {} func rows() {}', Object.keys(pages), (id) => pages[id], isCompared)
  assert.deepEqual([each(), each((id) => id === 'rows')], [['both', 'other'], ['rows', 'bar', 'other']])
  // Nothing is recorded in an empty folder, so every state of every component is missing.
  const empty = units().flatMap((unit) => find(unit, [], plan()))
  assert.ok(empty.length > 0 && empty.every(({ shown }) => !shown))
  console.log(`自我檢查：${right} 張圖和 5 種程式都認對了`)
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const options = process.argv.slice(2)
  const wanted = options.filter((one) => !one.startsWith('--'))
  const folder = resolve(options.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length) ?? join(build, 'recordings'))
  if (options.includes('--selftest')) selftest()
  else if (options.includes('--plan')) console.log(JSON.stringify(plan(), null, 1))
  else {
    const found = look(folder, (name) => wanted.length === 0 || wanted.includes(name))
    for (const unit of found) {
      if (missingLine(unit)) console.log(missingLine(unit))
      if (options.includes('--all')) for (const { title, shown } of unit.states) if (shown) console.log(`  ${unit.name}｜${title}：${shown}`)
    }
    const all = found.flatMap(({ states }) => states)
    const missing = all.filter(({ shown }) => !shown).length
    const needless = found.flatMap((unit) => unit.needless).length
    console.log(`${found.length} 個元件和產品要看 ${all.length} 種狀態，${all.length - missing} 種有錄，${missing} 種沒有`)
    if (isRelease && missing + needless > 0) process.exitCode = 1
  }
}
