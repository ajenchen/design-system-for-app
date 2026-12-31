#!/usr/bin/env node
// Everything that Apple writes about iPhone Duo, and what keeps to it here from now on. duo-rules.json has every paragraph
// of the three pages, and beside it who looks after it: iOS, a part of this file, another check, or a person.
//
//   npm run ios:duo [-- --recordings=folder]     the Swift of the library and its products, their flows, the recorded screens
//   npm run ios:duo -- --pages                   also whether Apple has written or changed something since. Needs a network
//   npm run ios:duo -- --release                 also what an eye has to see, when it changed since somebody looked
//   npm run ios:duo -- --seen <name …>           somebody looked at these flows with the questions of --release
//   npm run ios:duo -- --selftest
//
// For an app that uses the library `app-design-system check` does the same, all but the pages.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { products, recordings } from './definitions.mjs'
import { definitions, root } from './project.mjs'
import { bare, blockAt, endOfCall, lineAt } from './swift-rules.mjs'

// ── Swift ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

/** Wherever it stands. `strings` looks into the words between quotation marks too. */
const anywhere = [
  ['device', /\buserInterfaceIdiom\b|\bUIScreen\.main\b|\bUIDevice\.current\.orientation\b|\b[iI]nterfaceOrientation\b|\bonHingeChange\b/g, '照裝置、方向或摺的角度決定。照這一塊有多寬：horizontalSizeClass、ViewThatFits'],
  ['width', /\.frame\([^()\n]*\b(?:width|minWidth): (?:[3-9]\d\d|\d{4,})\b/g, '寫死的寬度，另一個螢幕放不下或太窄。用 maxWidth 或容器的寬度'],
  ['bars', /\b(?:UIToolbar|UINavigationBar|UITabBar)\(/g, '自己做的橫條不會自己到旁邊。用 .toolbar 和 TabView'],
  ['no-side', /\.toolbarVerticalBehavior\(\s*\.disabled/g, '不讓按鈕到旁邊。只有整頁只剩一個「關閉」時可以'],
  ['safe-area', /\.ignoresSafeArea\(/g, '蓋到旁邊的按鈕、鏡頭和時間底下。只有背景和佔滿整個螢幕的鏡頭、照片可以'],
  ['columns', /\bcount: (?:[3579]|1[1357])\)/g, '單數欄，摺線會切過中間那一欄。用雙數欄，或 .adaptive'],
]

/** A standard control that iOS knows, or a component that is one. What it opens has its own rules. */
const text = /(?<![\w.])Button\((?!role: \.(?:cancel|close|confirm)\))(?=[^\n]*")(?![^\n]*systemImage)/g
const custom = /(?<=(?:^|[{};])[ \t]*)(?:ProgressView|Gauge|HStack|VStack|ZStack|Text)(?=\s*[({])/gm
const parts = /\.toolbar(?:\([^()\n]*\))? ?\{|\bsome ToolbarContent \{/g
const item = /\bToolbarItem(?:Group)?(\([^\n]*?\))? \{/g

/** A picture as the whole of a button: what goes into 「⋯」 has no words then. */
// The picture of the person has its title in `label:`. In a `Label` iOS takes only the image out of it: square, and wide.
const untitled = /\blabel: \{\s*(?:(?:Image|AsyncImage)\(|Avatar\((?![^{}]*size: \.bar,\s*label:))/g

/** The code without what its buttons do and its menus open: only what stands in the bar. */
function seen(code) {
  let kept = code
  for (const { index, 0: found } of code.matchAll(/(?<![\w.])(?:Menu|MoreMenu|ToolbarOverflowMenu|Picker)\b(?:\([^\n]*?\))? \{/g)) {
    const [from, inner] = [index + found.length, blockAt(code, index + found.length)]
    kept = kept.slice(0, from) + inner.replace(/[^\n]/g, ' ') + kept.slice(from + inner.length)
  }
  for (const { index, 0: found } of code.matchAll(/\.(?:confirmationDialog|alert|sheet|popover|fullScreenCover)(?=\()/g)) {
    const end = endOfCall(code, index + found.length)
    kept = kept.slice(0, index) + kept.slice(index, end).replace(/[^\n]/g, ' ') + kept.slice(end)
  }
  return kept
}

/** The two components that do it the way Apple wants. */
const home = { ellipsis: '/MoreMenu.swift', jumps: '/EditListButton.swift' }

function inBars(source) {
  const [code, found] = [bare(source), new Map()]
  const add = (rule, at, fault) => found.set(`${rule} ${at}`, { rule, index: lineAt(source, at), fault })
  for (const bar of code.matchAll(parts)) {
    const start = bar.index + bar[0].length
    const inner = seen(blockAt(code, start))
    // The strings are spaces in `code`, and stand at the same place in `source`.
    const words = source.slice(start, start + inner.length).split('').map((one, at) => (inner[at] === ' ' && one !== '"' && !/[\w.]/.test(one) ? ' ' : one)).join('')
    for (const { index } of words.matchAll(/systemImage: "ellipsis(?:\.circle)?"/g)) add('ellipsis', start + index, '「⋯」留給 iOS 收放不下的按鈕。自己的「更多」用 MoreMenu，別的選單換一個圖示')
    for (const { index } of inner.matchAll(/(?<![\w.])Spacer\(|\.padding\(/g)) add('spacing', start + index, '自己排按鈕的距離。用 ToolbarItemGroup 分組，或 ToolbarSpacer')
    for (const { index } of inner.matchAll(/(?<![\w.])EditButton\(/g)) add('jumps', start + index, '「編輯」在上面，✓ 會跑到旁邊。用 EditListButton()')
    for (const { index } of words.matchAll(text)) if (inner[index] === 'B') add('text-only', start + index, '只有字的按鈕到不了旁邊。有合適的圖示就加 systemImage')
    for (const { index } of inner.matchAll(untitled)) add('no-title', start + index, '按鈕只有圖。收進「⋯」時要有字：Button("新增", systemImage: "plus")')
    for (const { index, 0: opener, 1: place = '' } of inner.matchAll(item)) {
      if (/\.(?:principal|title|subtitle|largeTitle|largeSubtitle|keyboard)\b/.test(place)) continue
      const from = index + opener.length
      const body = blockAt(inner, from)
      const after = inner.slice(from + body.length + 1, from + body.length + 120)
      if (/^\s*\.(?:axisBehavior|staysWithSymbols)\(/.test(after)) continue
      for (const one of body.replace(/\{[^{}]*\}/g, (part) => (/ProgressView|Text\(/.test(part) && /if |else/.test(body) ? part : ' '.repeat(part.length))).matchAll(custom)) {
        add('jumps', start + from + one.index, '不是按鈕，到不了旁邊，換成它的時候會跳位置。在 ToolbarItem 後面加 .staysWithSymbols()')
      }
    }
  }
  return [...found.values()]
}

function arrangements(source) {
  const code = bare(source)
  const around = [...code.matchAll(/(?<![\w.])(?:List|Form|ScrollView|NavigationSplitView)\b[^\n{]*\{/g)].flatMap(({ index, 0: opener }) => {
    const inside = /\bArrangementView\b/.exec(blockAt(code, index + opener.length))
    return inside ? [{ rule: 'arrangement', index: lineAt(source, index + opener.length + inside.index), fault: 'ArrangementView 在清單、捲動或分欄裡面，有一塊會碰不到。放到它外面' }] : []
  })
  return [...around, ...[...code.matchAll(/\bArrangementView\b[^\n{]*\{/g)].flatMap(({ index, 0: opener }) =>
    (/\b(?:NavigationStack|NavigationSplitView|TabView)\b/.test(blockAt(code, index + opener.length))
      ? [{ rule: 'arrangement', index: lineAt(source, index), fault: '換頁的東西在 ArrangementView 裡面。放到它外面' }] : []))]
}

/**
 * What Apple does not want on iPhone Duo: `[{ file, index, rule, fault }]`.
 * `hasReason(lines, index)` says whether the comment above names a page of Apple or a screen of iOS that does it.
 */
export function onDuo(sources, hasReason, { isLibrary = false } = {}) {
  return sources.flatMap(({ file, text: source }) => {
    const [code, lines] = [bare(source), source.split('\n')]
    const everywhere = anywhere.flatMap(([rule, pattern, fault]) => [...code.matchAll(pattern)].map(({ index }) => ({ rule, index: lineAt(source, index), fault })))
      // A picture that is drawn, and a ground, have no buttons.
      .filter(({ rule, index }) => !(rule === 'width' && source.includes('ImageRenderer')) && !(rule === 'safe-area' && /background/i.test(lines[index])))
    return [...everywhere, ...inBars(source), ...arrangements(source)]
      .filter(({ index, rule }) => !hasReason(lines, index) && !(isLibrary && home[rule] && file.endsWith(home[rule]))).map((one) => ({ file, ...one }))
  })
}

/** The project of an app has to let the phone be turned and share its display. */
export const inProject = (project) => [
  ...(/UIRequiresFullScreen\s*=\s*"?(?:YES|true)/.test(project) ? ['UIRequiresFullScreen：分割畫面時打不開，拿掉'] : []),
  ...[...project.matchAll(/UISupportedInterfaceOrientations(?:_\w+)?\s*=\s*"([^"]*)"/g)].map(([, all]) => all)
    .filter((all) => !['Portrait', 'LandscapeLeft', 'LandscapeRight'].every((one) => new RegExp(`UIInterfaceOrientation${one}\\b`).test(all)))
    .map(() => 'UISupportedInterfaceOrientations：直的、向左、向右都要有'),
]

// ── Flows ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

/** Every flow is walked on both displays of an iPhone Duo. One that cannot be says why: `"without": { "duo": "…" }`. */
export const notWalked = (flows) => flows.flatMap(({ name, flow }) => ['duo', 'duo-folded']
  .filter((device) => !flow.devices?.includes(device) && !flow.without?.[device]?.trim() && flow.iphone !== false)
  .map((device) => `${name}｜沒有在 ${device} 上走過。把它加進 devices`))

export const poses = { half: '半摺', upright: '打開直拿', sideways: '摺著橫拿' }
/** One flow of a product is seen in every pose. Its steps have these names. */
export const notHeld = (flows) => {
  const steps = new Set(flows.flatMap(({ flow }) => (flow.devices?.includes('duo') ? Object.keys(flow.nodes) : [])))
  return Object.entries(poses).filter(([step]) => !steps.has(step)).map(([step, what]) => `沒有一條流程走過「${what}」。在 duo 的一條流程裡加一步 ${step}`)
}

// ── The recorded screens ──────────────────────────────────────────────────────────────────────────────────────────────

const always = ['完成', '取消', '關閉']
/** Buttons in the bars, and those at the side. */
function buttonsOf({ system }) {
  const found = { bars: [], horizontal: [], side: [], all: new Set(), hasOverflow: false, navigation: [] }
  const visit = (one, inside) => {
    const { type, label, identifier, frame = [0, 0, 0, 0], children = [] } = one
    if (type === 'NavigationBar') found.navigation.push({ frame })
    if (type === 'Button') {
      const button = { label, identifier, frame }
      if (label) found.all.add(label)
      if (identifier === 'BottomOverflowBarButtonItem') found.hasOverflow = true
      if (inside === 'NavigationBar') found.horizontal.push(button)
      // The row above the keyboard is a toolbar too, and stays above it.
      if (inside === 'Toolbar' && frame[2] <= 48) found.side.push(button)
      if (inside) found.bars.push(button)
    }
    const next = ['NavigationBar', 'Toolbar'].includes(type) ? type : ['List', 'Cell', 'ScrollView', 'Keyboard'].includes(type) ? undefined : inside
    for (const child of children) visit(child, next)
  }
  for (const one of [system ?? []].flat()) visit(one)
  return found
}
const isBack = ({ identifier, label, frame }) => identifier === 'BackButton' || (frame[0] <= 24 && frame[2] >= 40 && frame[2] <= 48 && !always.includes(label))

/** What is wrong with one step on a Duo. `phone` is the same step on an iPhone, if there is one. */
function wrongOnDuo(screen, phone, device) {
  const [, , width, height] = screen.screen
  const own = buttonsOf(screen)
  const faults = []
  if (device === 'duo' && width > height && own.navigation.some(({ frame }) => frame[2] >= width - 1) && own.horizontal.some(({ label }) => label === '顯示側邊欄')) {
    faults.push('打開時清單不在旁邊，只看得到一件')
  }
  if (device === 'duo-folded' && width < height * 1.2) {
    const side = own.side.filter(({ frame }) => frame[0] > width * 0.8).toSorted((a, b) => a.frame[1] - b.frame[1])
    const first = side.findIndex((one) => one.identifier === 'BackButton' || ['取消', '關閉'].includes(one.label))
    if (first > 0) faults.push(`旁邊最上面要是返回或關閉，現在是「${side[0].label ?? side[0].identifier}」`)
    for (const { label, frame } of own.horizontal) {
      if (label && frame[2] <= 48 && !always.includes(label) && label !== '清除文字') faults.push(`「${label}」留在上面，沒有跟別的圖示一起到旁邊`)
    }
  }
  // While somebody searches, iOS puts the other buttons away.
  if (phone && !own.all.has('清除文字')) {
    const theirs = buttonsOf(phone)
    const alike = (label) => label.replace(/\d+/g, '#')
    const all = new Set([...own.all].map(alike))
    for (const button of theirs.bars) {
      if (!button.label || all.has(alike(button.label))) continue
      if (isBack(button)) {
        if (device === 'duo-folded' && !own.bars.some(isBack)) faults.push('沒有返回')
      } else if (always.includes(button.label)) faults.push(`「${button.label}」不見了，或被收進「⋯」`)
      else if (!own.hasOverflow) faults.push(`iPhone 上有「${button.label}」，這裡沒有`)
    }
  }
  return faults
}

/** What lies across the fold of a half open phone. What a list or a page fills may reach over it. */
function acrossFold(screen) {
  const [, , width, height] = screen.screen
  const axis = width > height ? 0 : 1
  const fold = [width, height][axis] / 2
  const found = []
  const visit = ({ type, label, name, frame, children = [] }) => {
    if (frame && ['Button', 'Text', 'TextField', 'Switch', 'Image', 'Slider'].includes(type) && frame[axis] < fold - 4 && frame[axis] + frame[axis + 2] > fold + 4) {
      found.push(`${type}「${String(label ?? name ?? '').slice(0, 20)}」被摺線切過`)
    }
    for (const child of children) visit(child)
  }
  for (const one of [screen.system ?? []].flat()) visit(one)
  return found
}

/** All recorded steps on a Duo: `name/step｜what`. What is not recorded yet is not looked at, and `looked` counts the rest. */
export function onScreens(folder, wanted = recordings) {
  const read = (name, step) => {
    const file = join(folder, name, `${step}.json`)
    return existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : undefined
  }
  let looked = 0
  const signs = {}
  const faults = wanted.filter(({ flow, device }) => flow && device.startsWith('duo')).flatMap(({ name, flow, device, graph }) => {
    const screens = Object.keys(graph.nodes).map((step) => [step, read(name, step)]).filter(([, screen]) => screen)
    if (screens.length > 0) signs[name] = signOf(screens)
    return screens.flatMap(([step, screen]) => {
      looked += 1
      const found = wrongOnDuo(screen, read(flow, step), device)
      if (step === 'half') found.push(...acrossFold(screen))
      return [...new Set(found)].map((fault) => `${name}/${step}｜${fault}`)
    })
  })
  // An empty folder must not look like one without a fault.
  if (existsSync(folder) && looked === 0) faults.push(`${folder} 裡沒有一個 iPhone Duo 的畫面，檢查沒有做`)
  return { looked, faults, signs }
}

// ── What only an eye can judge ────────────────────────────────────────────────────────────────────────────────────────

const notes = fileURLToPath(new URL('./duo-seen.json', import.meta.url))
/** Where the bars, the lists and their buttons stand on each step. Other words in a list do not make it another picture. */
function signOf(screens) {
  const around = (frame) => frame.map((one) => Math.round(one / 8))
  return createHash('sha256').update(JSON.stringify(screens.map(([step, screen]) => {
    const lists = []
    const visit = ({ type, frame, children = [] }) => {
      if (type === 'List' && frame) lists.push(around(frame.slice(0, 3)))
      children.forEach(visit)
    }
    for (const one of [screen.system ?? []].flat()) visit(one)
    return [step, screen.screen, lists, buttonsOf(screen).bars.map(({ label, identifier, frame }) => [label?.replace(/\d+/g, '#') ?? identifier, around(frame)])]
  }))).digest('hex').slice(0, 10)
}
/** The flows on a Duo that nobody has looked at since they changed. */
const notSeen = (signs, seen) => Object.entries(signs).filter(([name, sign]) => seen[name] !== sign).map(([name]) => `${name}｜${seen[name] ? '排法變了，要再看一次' : '還沒有人看過'}`)

// ── What Apple writes ─────────────────────────────────────────────────────────────────────────────────────────────────

const table = fileURLToPath(new URL('./duo-rules.json', import.meta.url))
/** The parts of this file that a row of the table can name. */
const ownParts = [...anywhere.map(([rule]) => rule), 'ellipsis', 'spacing', 'jumps', 'text-only', 'no-title', 'arrangement', 'project', 'flows', 'side-by-side', 'order', 'same-controls', 'fold', 'poses']
const others = ['iOS', 'look', 'Layout.spec.md', 'check-on-mac', 'not ours', 'says']

/** The paragraphs of a page of Apple's documentation, without its headings, links and code. */
function paragraphsOf(page) {
  const names = page.references ?? {}
  const inline = (nodes = []) => nodes.map((one) => one.text ?? one.code ?? (one.type === 'reference' ? one.overridingTitle ?? names[one.identifier]?.title ?? '' : inline(one.inlineContent))).join('')
  const visit = (blocks = []) => blocks.flatMap((block) => {
    if (block.type === 'paragraph') return [inline(block.inlineContent).trim()]
    if (block.type === 'table') return block.rows.flat().flatMap(visit)
    return [...(block.items ?? block.tabs ?? block.columns ?? []).flatMap(({ content }) => visit(content)), ...visit(block.content)]
  })
  // A line of a few words is a name or a cell of a table.
  return (page.primaryContentSections ?? []).flatMap(({ content }) => visit(content)).filter((one) => one.split(' ').length > 6)
}
const mark = (words) => createHash('sha256').update(words.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim()).digest('hex').slice(0, 10)

function changedPages(rules, fetchPage) {
  return Object.entries(rules).flatMap(([address, rows]) => {
    const now = paragraphsOf(fetchPage(address))
    if (now.length < 10) return [`${address}｜讀不到內容，檢查沒有做`]
    const known = new Set(rows.map(([hash]) => hash))
    const there = new Set(now.map(mark))
    return [
      ...now.filter((one) => !known.has(mark(one))).map((one) => `${address}｜多了或改了：[${JSON.stringify(mark(one))}, ${JSON.stringify(one.slice(0, 90))}, "由誰看著"]\n      ${one}`),
      ...rows.filter(([hash]) => !there.has(hash)).map(([, says]) => `${address}｜不在了：${says}…`),
    ]
  })
}
const wrongRows = (rules) => Object.values(rules).flat().flatMap(([, says, by]) => {
  const unknown = String(by ?? '').split(', ').filter((one) => !ownParts.includes(one) && !others.includes(one))
  return unknown.length > 0 ? [`${says}…｜沒有這一種看著的方法：${unknown.join('、') || '沒寫'}`] : []
})

function fetchPage(address) {
  const [, path] = /^https:\/\/developer\.apple\.com\/(.+)$/.exec(address)
  const from = `https://developer.apple.com/tutorials/data/${path}.json`
  return JSON.parse(execFileSync('curl', ['--silent', '--show-error', '--fail', '--location', '--compressed', '--max-time', '60', '--retry', '4', from], { encoding: 'utf8', maxBuffer: 1e8 }))
}

// ── What it says ──────────────────────────────────────────────────────────────────────────────────────────────────────

function selftest() {
  const inBar = (code) => `struct Page: View {\n    var body: some View {\n        List {}\n        .toolbar {\n            ${code}\n        }\n    }\n}`
  const rulesIn = (code, hasReason = () => false) => onDuo([{ file: 'Page.swift', text: code }], hasReason).map(({ rule }) => rule)
  const wrong = {
    device: 'if UIDevice.current.userInterfaceIdiom == .pad {}', width: 'Card().frame(width: 390)', bars: 'let bar = UIToolbar()', 'no-side': 'Page().toolbarVerticalBehavior(.disabled)',
    'safe-area': 'Card().ignoresSafeArea()', 'no-title': inBar('ToolbarItem { Button { add() } label: { Image(systemName: "plus") } }'),
    columns: 'LazyVGrid(columns: Array(repeating: GridItem(), count: 3)) {}', ellipsis: inBar('Menu("更多", systemImage: "ellipsis") { Button("排序") {} }'),
    spacing: inBar('Spacer()'), jumps: inBar('ToolbarItem { EditButton() }'), 'text-only': inBar('Button("選取") { select() }'),
    arrangement: 'ArrangementView {\n    NavigationStack {}\n}',
  }
  assert.deepEqual(rulesIn('List {\n    ArrangementView {}\n}'), ['arrangement'])
  assert.equal(notHeld([{ flow: { devices: ['duo'], nodes: { half: {}, upright: {} } } }]).length, 1)
  for (const [rule, code] of Object.entries(wrong)) assert.deepEqual(rulesIn(code), [rule], code)
  assert.deepEqual(rulesIn(wrong.device, () => true), [])
  const turning = 'ToolbarItem(placement: .confirmationAction) {\n    if isWorking {\n        ProgressView()\n    } else {\n        Button("傳送", systemImage: "checkmark", role: .confirm, action: send)\n    }\n}'
  assert.deepEqual(rulesIn(inBar(turning)), ['jumps'])
  for (const code of [
    inBar(`${turning}\n.staysWithSymbols()`), inBar('Button("新增", systemImage: "plus") { add(Text("一")) }'), inBar('Menu("排序", systemImage: "arrow.up.arrow.down") { Button("名稱") {} }'),
    inBar('ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) {} }'), inBar('ToolbarItem(placement: .principal) { Text("訂單") }'), 'Button("選取") {}', 'GridItem(.adaptive(minimum: 130))',
    'Card().frame(maxWidth: 480)', 'LazyVGrid(columns: Array(repeating: GridItem(), count: 2)) {}',
  ]) assert.deepEqual(rulesIn(code), [], code)
  assert.equal(inProject('INFOPLIST_KEY_UIRequiresFullScreen = YES;\nINFOPLIST_KEY_UISupportedInterfaceOrientations = "UIInterfaceOrientationPortrait";').length, 2)
  assert.deepEqual(notWalked([{ name: 'a', flow: { devices: ['ipad', 'duo'] } }, { name: 'b', flow: { without: { duo: '沒有照片', 'duo-folded': '沒有照片' } } }, { name: 'c', flow: { devices: ['duo', 'duo-folded'] } }]).length, 1)

  const button = (label, frame, identifier) => ({ type: 'Button', label, identifier, frame })
  const bar = (type, frame, ...children) => ({ type, frame, children })
  const phone = { screen: [0, 0, 402, 874], system: [bar('NavigationBar', [0, 62, 402, 54], button('訂單', [16, 62, 44, 44]), button('分享', [288, 66, 38, 36]), button('完成', [346, 66, 36, 36]))] }
  const folded = (...children) => ({ screen: [0, 0, 466, 678], system: [bar('NavigationBar', [0, 24, 466, 58]), bar('Toolbar', [0, 0, 466, 678], ...children)] })
  const [back, done, share] = [button(undefined, [399, 179, 38, 38], 'BackButton'), button('完成', [399, 239, 38, 38]), button('分享', [399, 299, 38, 38])]
  const more = button('更多', [399, 299, 38, 38], 'BottomOverflowBarButtonItem')
  const faults = (screen, device = 'duo-folded') => wrongOnDuo(screen, phone, device).length
  assert.equal(faults(folded(back, done, share)), 0)
  assert.equal(faults(folded(back, done, more)), 0, 'the system may put away what is less important')
  assert.equal(faults(folded(back, more)), 1, 'Done is put away')
  assert.equal(faults(folded(back, done)), 1, 'Share is gone')
  assert.equal(faults(folded(done, share)), 1, 'there is no way back')
  assert.equal(faults(folded(button('分享', [399, 120, 38, 38]), back, done)), 1, 'something stands above Back')
  assert.equal(faults({ ...folded(back, done), system: [bar('NavigationBar', [0, 24, 466, 58], button('分享', [340, 30, 38, 36])), ...folded(back, done).system] }), 1, 'a symbol stays on top')
  const open = (width) => ({ screen: [0, 0, 951, 669], system: [bar('NavigationBar', [0, 24, width, 58], button('顯示側邊欄', [24, 28, 40, 40]), done, share)] })
  assert.equal(faults(open(951), 'duo'), 1, 'the list is hidden')
  assert.equal(faults(open(340), 'duo'), 0)
  assert.equal(acrossFold({ screen: [0, 0, 951, 669], system: [button('借用', [440, 300, 80, 40]), button('歸還', [500, 300, 80, 40]), bar('List', [0, 0, 951, 669])] }).length, 1)

  const words = (...lines) => ({ primaryContentSections: [{ content: lines.map((line) => ({ type: 'paragraph', inlineContent: [{ type: 'text', text: line }] })) }] })
  const lines = [...'abcdefghijkl'].map((one) => `${one} is a rule that has more than six words.`)
  const rules = { page: lines.map((line) => [mark(line), line, 'iOS']) }
  assert.deepEqual(changedPages(rules, () => words(...lines)), [])
  assert.equal(changedPages(rules, () => words(...lines, 'One more rule that nobody has read until today.')).length, 1)
  assert.equal(changedPages(rules, () => words(...lines.slice(1))).length, 1)
  assert.equal(changedPages(rules, () => words()).length, 1, 'a page that cannot be read is red')
  assert.equal(wrongRows({ page: [['a', 'x', 'nobody'], ['b', 'y'], ['c', 'z', 'iOS, fold']] }).length, 2)
  const page = (label, y) => [['list', { screen: [0, 0, 440, 700], system: { type: 'Window', children: [{ type: 'Toolbar', children: [{ type: 'Button', label, frame: [390, y, 44, 44] }] }] } }]]
  const signs = { act: signOf(page('更多 3', 100)) }
  assert.deepEqual(notSeen(signs, signs), [])
  assert.deepEqual(notSeen({ act: signOf(page('更多 4', 101)) }, signs), [], 'another number is the same picture')
  assert.equal(notSeen({ act: signOf(page('更多 3', 300)) }, signs).length, 1, 'a button somewhere else has to be looked at')
  assert.equal(notSeen(signs, {}).length, 1)
  console.log('Everything that is wrong on an iPhone Duo is found.')
}

function main() {
  const rules = JSON.parse(readFileSync(table, 'utf8'))
  const names = new Set(recordings.map(({ name }) => name))
  /** A page of Apple, or a recorded screen of iOS, in the comment above. */
  const hasReason = (lines, index) => {
    let at = index
    while (/^\s*\/\//.test(lines[at - 1] ?? '')) at -= 1
    const why = lines.slice(at, index).join(' ')
    return /https:\/\/(?:developer|support)\.apple\.com\//.test(why) || (why.match(/\b[a-z]+(?:-[a-z]+)+\b/g) ?? []).some((name) => origins.includes(`"${name}`) || names.has(name))
  }
  const origins = readdirSync(join(root, 'Sources/AppDesignSystem'), { recursive: true }).filter((file) => file.endsWith('.spec.md')).map((file) => readFileSync(join(root, 'Sources/AppDesignSystem', file), 'utf8')).join('\n').replaceAll('`', '"')
  const swift = [join(root, 'Sources/AppDesignSystem'), definitions].flatMap((folder) => readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.swift'))
    .map((file) => ({ file: relative(root, join(folder, file)), text: readFileSync(join(folder, file), 'utf8') })))
  const folder = resolve(process.argv.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length) ?? join(root, 'build/recordings'))
  const { looked, faults, signs } = onScreens(folder)
  const seen = existsSync(notes) ? JSON.parse(readFileSync(notes, 'utf8')) : {}
  // Somebody has looked at these with the questions below.
  const wasSeen = process.argv.includes('--seen') ? process.argv.slice(process.argv.indexOf('--seen') + 1).filter((one) => !one.startsWith('--')) : []
  for (const name of wasSeen) {
    assert.ok(signs[name], `${name}: no such flow on an iPhone Duo in ${folder}`)
    seen[name] = signs[name]
  }
  if (wasSeen.length > 0) writeFileSync(notes, `${JSON.stringify(Object.fromEntries(Object.entries(seen).filter(([name]) => names.has(name)).toSorted()), null, 2)}\n`)
  const unseen = process.argv.includes('--release') ? notSeen(signs, seen) : []
  const project = join(root, 'Catalog/Catalog.xcodeproj/project.pbxproj')
  const found = {
    'Apple 的一句話沒有人看著': wrongRows(rules),
    '程式。真的要這樣，上面的註解寫 Apple 的網址，或 iOS 哪一個畫面也這樣': onDuo(swift, hasReason, { isLibrary: true }).map(({ file, index, fault }) => `${file}:${index + 1}｜${fault}`),
    專案: inProject(readFileSync(project, 'utf8')),
    流程: [...notWalked(products), ...notHeld(products)],
    錄到的畫面: faults,
    '還沒有用眼睛看過。每一張對著下面的問題看，再加上 --seen <名稱>': unseen,
    'Apple 的頁面跟上次讀的不一樣。讀過，寫進 duo-rules.json': process.argv.includes('--pages') ? changedPages(rules, fetchPage) : [],
  }
  for (const [title, list] of Object.entries(found)) if (list.length > 0) console.log(`\n${title}：${list.length}\n${list.map((one) => `  ${one}`).join('\n')}`)
  if (unseen.length > 0) console.log(`\n機器看不出來的：\n${Object.values(rules).flat().filter(([, , by]) => by.split(', ').includes('look')).map(([, says]) => `  ${says}…`).join('\n')}`)
  const count = Object.values(found).flat().length
  console.log(`\nApple 寫的 ${Object.values(rules).flat().length} 段都有人看著，看了 ${looked} 個錄到的畫面。${count > 0 ? `要改 ${count} 處` : '沒有要改的'}`)
  if (count > 0) process.exitCode = 1
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (process.argv.includes('--selftest')) selftest()
  else main()
}
