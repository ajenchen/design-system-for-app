#!/usr/bin/env node
// Prints everything in the library that does not come from iOS, by what it rests on: the same rows as the page
// 「我們自己做的地方」 of the Storybook. Fails when a specification does not say it in the form that the page can read, when a
// row has no basis that counts (docs/ios-component.md「依據怎麼寫」), and when 「iOS 壞掉：」 stands anywhere but in that table, where the
// page and the list for the user do not find it. It also fails when a distance of iOS stands between two things
// that it does not belong to: 「誰到誰」 in Layout.spec.md says which component uses which; and when the value of a field is
// more than words: 「值只寫字」 in LabeledContent.spec.md; and when a row of our own stands above a list without the
// distance that iOS does not keep for it, or a list with a bar of its own lacks `columnMargins()`: 「左右邊距」 in
// Layout.spec.md; and when a list has a style of its own without a comment above it that names where iOS does the same:
// 「清單的樣子」 in List.spec.md; and when a page puts a control of iOS
// into a bar by hand instead of something of the library; and when something that nobody sees lies around, behind or over
// a part of iOS and does not stand beside that part alone: 「看不見的東西」 in Layout.spec.md; and when a modifier chooses in the place of iOS and no comment
// above it says why: Apple's sentence, a page of its apps, or the fault that it goes round; and when a table says where
// something stands as on a screen of iOS, and nobody measured how far from the thing beside it; and when a sheet or a
// question belongs to a section, and so to each of its rows; and when something is wrong that would be wrong in every app
// (`wrongAnywhere`): a size that does not grow, an action that only one size of text has, a picture that VoiceOver cannot read.
//
//   node scripts/ios/not-native.mjs [component …]     only these components
//   node scripts/ios/not-native.mjs --selftest        breaks what it looks for in Swift, and fails unless it is found
//
// What was checked in the simulator is known from the recordings in build/recordings. `npm run ios:measured` says more.
import assert from 'node:assert/strict'
import { readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { allowedByUser, groupsOf, isAllNative, jobHeading, levels, readNotNative } from '../../apps/template/src/ios/not-native.ts'
import { faultSet, isProof } from '../../apps/template/src/ios/graph.ts'
import { appsAnywhere, appsInBrackets } from './apple-apps.mjs'
import { codeOf, components, recordings } from './definitions.mjs'
import { isDistance, measureAll, readMeasures } from './measures.mjs'
import { root, specs } from './project.mjs'
import { hasProof, hasScreen } from './proofs.mjs'
import { barsWithoutDistance, barsWithoutMargins, buttonsInTheMiddle, choicesOfOurs, controlsInBars, dayAndTimeJoined, distance, listStyles, openedByRows, unseenAlone, valuesWithMoreThanWords, wrongAnywhere } from './swift-rules.mjs'

const isSelftest = process.argv.includes('--selftest')
const wanted = process.argv.slice(2).filter((one) => !one.startsWith('--'))
const files = readdirSync(specs, { recursive: true })

/** Distances without a name, and names that a component uses without being in the table for that pair, or the reverse. */
function borrowedDistances() {
  const table = new Map(readFileSync(join(specs, 'Layout/Layout.spec.md'), 'utf8').split('\n')
    .filter((line) => /^\|.*`RowMetrics\.\w+`/.test(line))
    .map((line) => [/`RowMetrics\.(\w+)`/.exec(line)[1], line.split('|').at(-2).split('、').map((name) => name.trim())]))
  const faults = []
  const uses = new Map([...table.keys()].map((name) => [name, new Set()]))
  // What all components share stands in 「Layout」.
  const shared = readdirSync(join(specs, '../Common')).map((name) => join('../Common', name))
  for (const file of [...files, ...shared].filter((name) => name.endsWith('.swift'))) {
    const component = basename(dirname(file)).replace('Common', 'Layout')
    for (const [index, line] of readFileSync(join(specs, file), 'utf8').split('\n').entries()) {
      const place = `${file}:${index + 1}`
      if (distance.test(line)) faults.push(`${place}｜距離要有名字，或是不寫數字`)
      for (const [, name] of line.matchAll(/RowMetrics\.(\w+)/g)) {
        uses.get(name)?.add(component)
        if (!table.get(name)?.includes(component)) faults.push(`${place}｜表上沒有 ${component} 用 RowMetrics.${name}`)
      }
    }
  }
  for (const [name, components] of table) {
    for (const component of components.filter((one) => !uses.get(name).has(one))) {
      faults.push(`Layout.spec.md｜${component} 沒有用 RowMetrics.${name}`)
    }
  }
  return faults
}

/** Many rules look at the same files, so these are read once. */
const once = (read) => {
  let all
  return () => (all ??= read())
}
const swift = once(() => ['Sources', 'Catalog/Catalog', 'packaging/template'].flatMap((folder) =>
  readdirSync(join(root, folder), { recursive: true }).filter((name) => name.endsWith('.swift'))
    .map((file) => ({ file: `${folder}/${file}`, text: readFileSync(join(root, folder, file), 'utf8') }))))

/** The pages that show what iOS does alone, or what of it is wrong. */
const trials = /^Catalog\/Catalog\/Components\/(?:IOSFaults|IOSLayout)\/|\/ScrolledPages\.swift$/
const isNoTrial = ({ file }) => !trials.test(file)
const pages = () => swift().filter((one) => one.file.startsWith('Catalog/') && isNoTrial(one))

/** A day beside a name or at the end of a row that has no year. A sentence that somebody wrote is not looked at. */
function daysWithoutYear(sources) {
  const typed = /\b(?:subtitle|value|time|day|place|from|to): "[^"]*?(?<![年\d])\d{1,2}月\d{1,2}日/g
  const formatted = /\.(?:dateTime|interval)\.month\([^)]*\)\.day\(/g
  return sources.flatMap(({ file, text }) => [...text.matchAll(typed), ...text.matchAll(formatted)]
    .map(({ index }) => `${file}:${text.slice(0, index).split('\n').length}`))
}

/** The views of the library, which keep their distance to the edge of a bar themselves. */
const libraryViews = new Set(files.filter((file) => file.endsWith('.swift'))
  .flatMap((file) => [...readFileSync(join(specs, file), 'utf8').matchAll(/^public struct (\w+)[^{]*: View\b/gm)].map(([, name]) => name)))

const library = once(() => files.filter((file) => file.endsWith('.swift')).map((file) => ({ file: `Sources/AppDesignSystem/Components/${file}`, text: readFileSync(join(specs, file), 'utf8') }))
  .concat(readdirSync(join(specs, '../Common')).filter((file) => file.endsWith('.swift')).map((file) => ({ file: `Sources/AppDesignSystem/Common/${file}`, text: readFileSync(join(specs, '../Common', file), 'utf8') }))))
/** Every page of a product, and of the examples those that are no trial. */
const catalog = once(() => {
  const folder = join(root, 'Catalog/Catalog')
  const examples = components.flatMap((set) => set.examples.filter((one) => !isProof(set, one) && set.component !== faultSet)
    .map((one) => codeOf(`${set.component.toLowerCase()}-${one.id}`))).join('\n')
  return readdirSync(folder, { recursive: true }).filter((file) => /^(?:Components|Products)\/.*\.swift$/.test(file) && !file.includes(`/${faultSet}/`)).map((file) => ({
    file: `Catalog/Catalog/${file}`, text: readFileSync(join(folder, file), 'utf8'),
    isShown: file.startsWith('Products/') ? undefined : (block) => examples.includes(block),
  }))
})

/** Where everything that nobody sees stands beside the same thing without it. This is the only list. */
const layers = 'Catalog/Catalog/Components/Layout/Layers.swift'
const layersPage = () => readFileSync(join(root, layers), 'utf8')
const recorder = () => swift().filter(({ file }) => file.startsWith('Sources/SpecRecorder/'))

/** What the specification of the button has a rule for, with its basis. */
const stylesOfButton = new Set([...readFileSync(join(specs, 'Button/Button.spec.md'), 'utf8').matchAll(/`\.(glass\w*|border\w*)`/g)].map(([, style]) => style))

/** A sentence of Apple, a page of its apps or a fault that shows it, or what the user allowed, in the comment above or at the end of the line. */
function hasReason(lines, index) {
  let at = index
  while (/^\s*\/\//.test(lines[at - 1] ?? '')) at -= 1
  const comment = [...lines.slice(at, index), /\s\/\/ .*$/.exec(lines[index])?.[0] ?? ''].join(' ')
  const faults = [...comment.matchAll(/\biosfaults-[\w-]+/g)].some(([name]) => recordings.some((one) => one.name === name))
  const isAllowed = allowedByUser.some((one) => new RegExp(`使用者：${one}\\s*$`).test(comment.trimEnd()))
  return hasProof(lines, index) || faults || isAllowed || /https:\/\/(?:developer|support|apps)\.apple\.com\//.test(comment) || /[“"「][A-Z][^”"」]{15,}[”"」]/.test(comment)
}

const placeWords = /[上下前後]面|[上下]方|旁邊|中間|[左右兩]邊|離[^，。；]{0,10}(?:多遠|\d)/
const apps = new RegExp(`「(?:${[...appsInBrackets, ...appsAnywhere].join('|')})」`)
const isScreenOfIOS = (name) => hasScreen(name) || /^ioslayout-|-ios(?:-|$)/.test(name)
/** Without what the row quotes, what it points to and the names in the code. */
const ownWords = (text) => text.replace(/（`[^）]*）|`[^`]*`|\[[^\]]*\]\([^)]*\)|「[^」]*」|《[^》]*》/g, ' ')

/**
 * The rows and the lines of a list that say where something stands, as an app of Apple has it, and nobody measured
 * how far. The state of a comment stood below it as in Messages, its height and its colour were the same, and it
 * touched the comment.
 *
 * One needs a measure from one thing to another, or 「由 `Label` 排」 with the part of iOS that keeps the distance, or
 * 「模擬器量不到：」 and why.
 */
function placesWithoutDistance(specifications, { measures, codeIn }) {
  const distances = new Set(measures.filter(isDistance).map(({ id }) => id))
  return specifications.flatMap(({ name, text }) => {
    // Where a job is done says nothing about where something stands.
    const lines = text.split(/^(?=## )/m).map((section) => section.startsWith(`## ${jobHeading}`) ? section.replace(/^\|.*$/gm, '') : section).join('').split('\n')
    return lines.flatMap((line, index) => {
      const row = line.startsWith('|') ? rowAt(lines, index) : /^\s*- /.test(line) && { title: line.replace(/^\s*- /, ''), says: ownWords(line), source: line }
      // Where iOS is broken, ours stands elsewhere on purpose.
      if (!row || /iOS 壞掉：/.test(row.source)) return []
      const names = [...line.matchAll(/[a-zA-Z][\w-]+/g)].map(([one]) => one)
      const isFromScreen = apps.test(row.source.replace(/；位置：跟.+?不一樣.*/, '')) || names.some(isScreenOfIOS)
      if (!placeWords.test(row.says.replace(/跟[上下]面[^，。；]*一樣/g, '')) || !isFromScreen) return []
      if (names.some((one) => distances.has(one)) || /模擬器量不到：|位置：(?:不放東西|跟.+?不一樣，)/.test(line)) return []
      const parts = [...line.matchAll(/由 ?((?:`[^`]+`、?)+) ?排/g)].flatMap(([, list]) => [...list.matchAll(/`\.?(\w+)[^`]*`/g)].map(([, part]) => part))
      const missing = parts.filter((part) => !new RegExp(`\\b${part}\\b`).test(codeIn(name)))
      if (parts.length > 0 && missing.length === 0) return []
      return [`${name}.spec.md:${index + 1}｜${row.title.slice(0, 40)}：${missing.length > 0 ? `程式裡沒有 ${missing.join('、')}` : '說了在哪裡，沒有量離多遠'}`]
    })
  })
}

/** What a row of a table says itself, and what it rests on. Nothing for the two lines of its head. */
function rowAt(lines, index) {
  const start = lines.slice(0, index + 1).findLastIndex((_, at) => !lines[at - 1]?.startsWith('|'))
  if (index < start + 2) return
  const [titles, cells] = [lines[start], lines[index]].map((one) => one.replace(/^\||\|\s*$/g, '').split(/(?<!\\)\|/).map((cell) => cell.trim()))
  const isSource = titles.map((title) => /依據|來源|出處/.test(title))
  // What iOS has and why ours differs say nothing about where ours stands.
  const says = cells.filter((_, at) => !isSource[at] && !['iOS', '為什麼'].includes(titles[at])).map(ownWords).join('｜')
  return { title: cells[0], says, source: isSource.includes(true) ? cells.filter((_, at) => isSource[at]).join('；') : lines[index] }
}

function selftest() {
  const page = (bar, more = '') => [{ file: 'Page.swift', text: `List {}\n${bar}\n${more}` }]
  const right = [
    page('.segmentedBar { Picker("", selection: $page) {} }'),
    page('.safeAreaBar(edge: .bottom) { CommentComposer(text: $text) {} }'),
    page('.safeAreaBar(edge: .bottom) {\n  if canWrite { composer }\n}', 'var composer: some View { CommentComposer(text: $text) {} }'),
  ]
  const broken = [
    page('.safeAreaBar(edge: .top) { Picker("", selection: $page) {}.pickerStyle(.segmented) }'),
    page('.safeAreaInset(edge: .bottom) { VStack { Button("送出") {} } }'),
    page('.safeAreaBar(edge: .bottom) { if canWrite { button } }', 'var button: some View { Button("送出") {} }'),
  ]
  for (const one of right) assert.deepEqual(controlsInBars(one, libraryViews), [])
  for (const one of broken) assert.equal(controlsInBars(one, libraryViews).length, 1)

  const picker = 'Picker("排序", selection: $order) { Label("最新", systemImage: "clock") }'
  const words = [`Menu("排序") {\n  ${picker}\n}`, `ToolbarTitleMenu {\n  ${picker}\n}`, `Row().contextMenu {\n  ${picker}\n}`, `${picker} currentValueLabel: { Text("最新") }`,
    'LabeledContent("狀態") { Text("可借") }']
  const more = [picker, `Menu("排序") {}\n${picker}`, 'LabeledContent("狀態") { Label("可借", systemImage: "circle") }', 'LabeledContent("狀態") { Text("可借").font(.headline) }']
  const pictured = (text) => valuesWithMoreThanWords([{ file: 'Page.swift', text }])
  for (const one of words) assert.deepEqual(pictured(one), [])
  for (const one of more) assert.equal(pictured(one).length, 1, one)

  const openedIn = (text) => openedByRows([{ file: 'Page.swift', text }])
  assert.deepEqual(openedIn('List {\n  Section { Button("加入") {}.sheet(isPresented: $adds) {} }.headerProminence(.increased)\n}\n.sheet(isPresented: $adds) {}'), [])
  assert.equal(openedIn('Section {\n  row\n} footer: {\n  Text("選填")\n}\n.rows(.fromTop)\n.sheet(isPresented: $adds) {}')[0]?.index, 6)
  assert.equal(openedIn('ForEach(items) { row($0) }.alert("沒有了", isPresented: $asks) {}').length, 1)

  const composer = '.safeAreaBar(edge: .bottom) { CommentComposer(text: $text) { send() } }'
  const sided = [`List { row }.columnMargins()\n    .navigationTitle("留言")\n    ${composer}`, 'List(items) { row($0) }\n    .filterBar { Toggle("可借用", isOn: $isOn) }', `ScrollView {}${composer}`]
  const narrow = [`List(items, selection: $one) { row($0) }\n    // 最下面\n    ${composer}`, `Form { row }${composer}`, `List { row }\n    ${composer}\n    .columnMargins()`]
  const nearIn = (text) => barsWithoutMargins([{ file: 'Page.swift', text }])
  for (const one of sided) assert.deepEqual(nearIn(one), [], one)
  for (const one of narrow) assert.equal(nearIn(one).length, 1, one)
  assert.equal(nearIn(narrow[0])[0].index, 2)

  const atEnd = 'ToolbarSpacer(.flexible, placement: .bottomBar)\n', plus = 'ToolbarItem(placement: .bottomBar) {\n  Button("登記") {}\n}'
  const loneIn = (inner) => buttonsInTheMiddle([{ file: 'Page.swift', text: `List {}\n.toolbar {\n${inner}\n}` }])
  for (const one of [`${atEnd}${plus}`, 'ToolbarItem(placement: .bottomBar) { Text("剛剛更新") }', 'ToolbarItem { Button("登記") {} }', 'ToolbarItemGroup(placement: .bottomBar) { first\nsecond }']) assert.deepEqual(loneIn(one), [], one)
  assert.equal(loneIn(`if isEditing {\n${plus}\n} else {\n${plus}\n}`)[0]?.index, 3)

  for (const one of ['date.dayText(.numeric, today: today) + " " + date.formatted(date: .omitted, time: .shortened)', '"\\(date.dayText()) \\(date.formatted(date: .omitted, time: .shortened))"']) assert.ok(dayAndTimeJoined.test(one), one)
  for (const one of ['date.dayText(withTime: true)', 'isToday ? date.formatted(date: .omitted, time: .shortened) : date.dayText()', 'date.dayText(.numeric) + "歸還"']) assert.ok(!dayAndTimeJoined.test(one), one)

  const small = '    .navigationBarTitleDisplayMode(.inline)'
  const left = [
    'Button("借") {}\n    .buttonStyle(.glassProminent)',
    'Text("可借").foregroundStyle(.tint)',
    '// The HIG: "Use a small size where the space is tight and limited."\nBadge().controlSize(.small)',
    `struct Page: View {\n    ItemHeader("投影機")\n    NavigationStack {}\n${small}\n}`,
    'Text("可借").font(.headline)',
    '// 使用者：狀態色\nNotice().listRowBackground(Color.yellow)',
  ]
  const ours = [
    'Button("借") {}\n    .buttonStyle(.plain)',
    'List {}\n    .listRowBackground(Color.white)',
    '// It looks better.\nBadge().controlSize(.small)',
    `struct Page: View {\n    NavigationStack {}\n${small}\n}`,
    'Button("借") {}\n    .font(.headline)',
    'Card()\n    .background(Color(.systemGray6))',
    'Card().frame(height: 60)',
    '// 使用者：狀態色都可以\nNotice().listRowBackground(Color.yellow)',
  ]
  const chosenIn = (text) => choicesOfOurs([{ file: 'Page.swift', text }], { hasReason, stylesOfButton })
  for (const one of left) assert.deepEqual(chosenIn(one), [])
  for (const one of ours) assert.equal(chosenIn(one).length, 1, one)

  const image = 'Button {\n    choose()\n} label: {\n    Image(systemName: "star").font(.title)\n}'
  const inView = (code, more = '') => `struct Page: View {\n    ${more}\n    var body: some View {\n${code}\n    }\n}`
  const anyApp = [
    '// The disc is 18 wide in Messages, “The number stays the same with larger text”.\nMark()\n    .font(.system(size: 18))', 'Text(value).lineLimit(1)', 'Text("可借").foregroundStyle(dark ? .white : .black)',
    'Menu("更多") {\n    Button("分享") {}\n    Section { Button("刪除", role: .destructive) { asks = true } }\n}', 'row.swipeActions {\n    Button("刪除", role: .destructive) { asks = true }\n    Button("搬移⋯") {}\n}',
    'list.confirmationDialog("要刪除嗎？", isPresented: Binding { asks } set: { asks = $0 }) {\n    Button("刪除", role: .destructive) { store.delete(id) }\n}',
    'Picker("狀態", selection: $state) {\n    Text("全部").tag(nil)\n    Text("是").tag(true)\n    Text("否").tag(false)\n}', 'TextField("天數", value: $days, format: .number)\n    .keyboardType(.numberPad)',
    inView(`${image}\n.touchTarget()\n.accessibilityLabel("一顆星")`), inView('if isLarge { button } else { menu }\nif !isLarge { Text("多一行") }', '@Environment(\\.dynamicTypeSize.isAccessibilitySize) private var isLarge'),
    'List { row }.overlay(alignment: .bottom) { Text("3件") }', inView('mark.accessibilityAddTraits(isChosen ? .isSelected : [])', 'let isChosen: Bool'), 'Tab("喜好項目", systemImage: "star") {}', 'Text("無法載入器材")',
  ]
  const noApp = [
    'Text("可借").font(.system(size: 13))', 'Text(name).lineLimit(1)', 'Text("可借").foregroundStyle(.black)', '[GridItem(.fixed(130))]', 'row.contentState(.ready)', 'row.padding(.horizontal, 0)', 'page.id(UUID())',
    'Slider(value: $light) {} minimumValueLabel: { Image(systemName: "sun.max") }', 'Tab("新增預約", systemImage: "calendar") {}', 'Tab("預約", systemImage: "plus") {}', 'Button("允許") {}', 'Text("載入失敗")',
    'Menu("更多") {\n    Button("刪除", role: .destructive) { asks = true }\n    Button("分享") {}\n}', 'row.swipeActions {\n    Button("搬移⋯") {}\n    Button("刪除", role: .destructive) { asks = true }\n}',
    'Button("刪除", role: .destructive) { store.delete(id) }', 'Picker("提醒", selection: $reminds) {\n    Text("開").tag(true)\n    Text("關").tag(false)\n}', 'TextField("天數", value: $days, format: .number)',
    inView('Form { TextField("用途", text: $purpose) }\n.sheetCancelButton()'), inView(`${image}\n.touchTarget()`), inView(`${image}\n.accessibilityLabel("一顆星")`), inView('mark', 'let isChosen: Bool'),
    inView('if !isLarge { Button("加入") {} }', '@Environment(\\.dynamicTypeSize.isAccessibilitySize) private var isLarge'), 'List { row }.overlay(alignment: .bottom) { Button("加入") {} }',
  ]
  const wrongIn = (text) => wrongAnywhere([{ file: 'Page.swift', text }], hasReason).map(({ fault }) => fault)
  for (const one of anyApp) assert.deepEqual(wrongIn(one), [], one)
  for (const one of noApp) assert.equal(wrongIn(one).length, 1, `${one}: ${wrongIn(one)}`)

  const alone = (text, page, recorded = '') => unseenAlone([{ file: 'X.swift', text }], [{ file: 'Recorder.swift', text: recorded }], page)
  const reader = 'struct Finder: UIViewRepresentable {\n    func makeUIView() {}\n}'
  const compared = [
    [reader, 'Text("燈").background { Finder() }'],
    // The page names the modifier, and that brings the style.
    ['extension View {\n    func larger() -> some View {\n        buttonStyle(Larger())\n    }\n}\nprivate struct Larger: PrimitiveButtonStyle {\n    func makeBody() { label.hidden() }\n}', 'Button("借") {}.larger()'],
    ['struct Row: View {\n    var body: some View { Text("燈").contentShape(.rect) }\n}', 'Text("椅").contentShape(.rect)'],
    // It says how large it is and takes its place itself.
    ['struct Wheel: UIViewRepresentable {\n    func sizeThatFits() {}\n}', ''],
    ['struct Tint: ShapeStyle {}', ''],
    ['', 'Text("燈").spec("Text")', 'extension View {\n    func spec(_ name: String) {}\n}'],
  ]
  const neverCompared = [
    [reader, '// Finder\nText("Finder")'],
    ['struct Larger: PrimitiveButtonStyle {}', 'Button("借") {}'],
    ['struct AsHigh: Layout {}', ''],
    ['struct Row: View {\n    var body: some View { Text("燈").contentShape(.rect) }\n}', 'Row()'],
    // A page that shows one component says nothing about what stands in another.
    ['public struct Card: View {\n    var body: some View { Mark() }\n}\nstruct Mark: View {\n    var body: some View { image.fixedSize() }\n}', 'Card()'],
    ['', 'Text("燈")', 'extension View {\n    func specContent() {}\n}'],
  ]
  for (const one of compared) assert.deepEqual(alone(...one), [], one[0])
  for (const one of neverCompared) assert.equal(alone(...one).length, 1, one[0])

  const table = (basis) => ['# X', '層級：**自製**', '## 不是 iOS 給的', '| 項目 | 我們的 | iOS | 為什麼 | 依據 |', '|---|---|---|---|---|', `| 兩顆按鈕 | 在字的後面 | 沒有 | 要能取消 | ${basis} |`].join('\n')
  const placeless = (basis) => readNotNative([{ name: 'X', text: table(basis) }], components)[0].placeless
  const placed = [
    '從 iOS 推導：「訊息」；測試：testX；位置：跟「訊息」一樣，在字的兩邊（`conversation-photo`）',
    '從 iOS 推導：「訊息」；測試：testX；位置：跟「訊息」不一樣，這裡沒有泡泡',
    '從 iOS 推導：「訊息」；測試：testX；位置：不放東西', '從 iOS 推導：「訊息」；實測：x', '使用者：狀態色', 'Apple 規範：[Buttons](https://developer.apple.com/x)；測試：testX',
  ]
  // The first is what the specification of Comment said while × and ✓ stood in the wrong place.
  const silent = ['使用者：一列的排法；測試：testX', '從 iOS 推導：「訊息」；測試：testX', '從 iOS 推導：「訊息」；測試：testX；位置：跟「訊息」一樣，在字的兩邊', '從 iOS 推導：「訊息」；測試：testX；位置：在字的後面']
  for (const one of placed) assert.deepEqual(placeless(one), [], one)
  for (const one of silent) assert.equal(placeless(one).length, 1, one)

  const fault = 'iOS 壞掉：iosfaults-chinese-italic'
  const elsewhere = (text) => readNotNative([{ name: 'X', text }], components)[0].problems
  assert.deepEqual(elsewhere(table(fault)), [])
  assert.equal(elsewhere(`${table(fault)}\n\n- 中文用粗體。${fault}`).length, 1)
  assert.equal(elsewhere(`- 中文用粗體。${fault}\n\n${table(fault)}`).length, 1)
  assert.equal(elsewhere(`## 規則\n| 中文 | 粗體 | ${fault} |\n\n${table(fault)}`).length, 1)

  const known = { measures: [{ id: 'state-height', what: 'height' }, { id: 'state-gap', what: 'gap-y' }], codeIn: () => 'Label("已送達")' }
  const taken = (item, source, value) => placesWithoutDistance([{ name: 'X', text: `| 東西 | iOS 的來源 | 值 |\n|---|---|---|\n| ${item} | ${source} | ${value} |` }], known)
  const listed = (text) => placesWithoutDistance([{ name: 'X', text }], known)
  const below = '狀態寫在留言的下面'
  const far = [
    taken(below, '「訊息」的「已送達」（`conversation-sent`）；實測：state-height、state-gap', '灰色'),
    taken(below, '「訊息」的「已送達」（`conversation-sent`）；實測：state-height', '灰色，由 `Label` 排'),
    taken(below, '「訊息」的「已送達」；模擬器量不到：沒有網路', '灰色'), taken('狀態的字', '「訊息」的下面（`conversation-sent`）', '灰色'),
    taken(below, '[Labels](https://developer.apple.com/x)', '灰色'),
    listed('- 名稱寫在下面，跟「檔案」一樣（`files-folders`）。實測：state-gap'), listed('- 名稱寫在下面。'), listed('- 跟「檔案」一樣（`files-folders`）。'),
  ]
  const near = [
    // The specification of Comment said this while the state touched the comment.
    taken(below, '「訊息」的「已送達」（`conversation-sent`）；實測：state-height', '灰色'), taken(below, '「訊息」', '灰色'),
    taken('狀態', '`textfield-ios`', '離字 6'), taken(below, '「訊息」', '灰色，由 `HStack` 排'),
    listed('- 名稱寫在下面，跟「檔案」一樣（`files-folders`）。'),
  ]
  for (const [index, one] of far.entries()) assert.deepEqual(one, [], `far ${index}`)
  for (const [index, one] of near.entries()) assert.equal(one.length, 1, `near ${index}`)
  console.log(`自我檢查：${right.length + words.length + sided.length + left.length + anyApp.length + compared.length + placed.length + far.length} 種對的沒事，弄壞的 ${broken.length + more.length + narrow.length + ours.length + noApp.length + neverCompared.length + silent.length + near.length} 種都找到`)
}

if (isSelftest) {
  selftest()
  process.exit()
}

const specifications = files.filter((file) => file.endsWith('.spec.md'))
  .map((file) => ({ name: basename(file, '.spec.md'), text: readFileSync(join(specs, file), 'utf8') }))
const isWanted = ({ name }) => wanted.length === 0 || wanted.includes(name)
const all = readNotNative(specifications, components).filter(isWanted)

const placed = ({ file, index, fault }) => `  ${file}:${index + 1}｜${fault}`
const print = (title, lines) => console.log([`\n${title}`, ...lines].join('\n'))
const rows = ({ components }) => components.flatMap((one) => one.decisions
  .map(({ item, ours, native, ios, why, source }) =>
    `  ${[`${one.name}（${one.level}）`, item, ours, native ? `iOS 有：${native}` : `iOS 沒有${ios && `：${ios}`}`, why, source].join('｜')}`))
const names = (list) => (list.length > 0 ? [`  ${list.map(({ name }) => name).join('、')}`] : [])
const list = (kind) => all.flatMap((one) => one[kind].map((fault) => `  ${one.name}｜${fault}`))

console.log([...levels].reverse().map((level) => `${level} ${all.filter((one) => one.level === level).length}`).join('，'))
const states = Object.fromEntries(measureAll(readMeasures(), join(root, 'build/recordings')).map((one) => [one.id, one]))
for (const group of groupsOf(all, states).filter(({ id, count }) => count > 0 && id !== 'unfounded')) print(`${group.title}：${group.count} 項`, rows(group))
const native = all.filter(isAllNative)
print(`全部是 iOS 給的：${native.length} 個元件`, names(native))
const place = '沒寫 iOS 放在哪裡的（docs/ios-component.md「依據怎麼寫」的「位置」）'
for (const [kind, title] of [['unfounded', '沒有依據'], ['placeless', place], ['problems', '規格沒寫清楚的']]) {
  if (list(kind).length === 0) continue
  print(`${title}：${list(kind).length} 項`, list(kind))
  process.exitCode = 1
}
const code = swift()
const linesOf = (pattern) => swift().flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => (pattern.test(line) ? [{ file, index, fault: line.trim() }] : [])))
const unmeasured = placesWithoutDistance(specifications.filter(isWanted), {
  measures: readMeasures(), codeIn: (name) => code.filter(({ file }) => file.includes(`/Components/${name}/`)).map(({ text }) => text).join('\n'),
})
/** What is looked for in all of the code: where the rule stands, and what breaks it. */
const inCode = wanted.length > 0 ? [] : [
  ['借錯的距離（Layout.spec.md「誰到誰」）', borrowedDistances()],
  ['不只是字的值（LabeledContent.spec.md「值只寫字」）', valuesWithMoreThanWords(code)],
  ['沒有年份的日子，用 dayText()（Writing.spec.md「日子」）', daysWithoutYear(code)],
  ['自己接在一起的日子和時間，用 dayText(withTime: true)（Writing.spec.md「日子」）', linesOf(dayAndTimeJoined)],
  ['貼住清單的一排（Layout.spec.md「左右邊距」）', barsWithoutDistance(pages())],
  ['有橫條、卡片會太靠邊的清單（Layout.spec.md「左右邊距」）', barsWithoutMargins(code.filter(isNoTrial))],
  ['替 iOS 決定的，上面要有註解寫 Apple 的一句話、iosfaults-… 或 iOS 自己這樣做的畫面', choicesOfOurs([...library(), ...catalog()], { hasReason, stylesOfButton })],
  ['在哪個 app 都不對的，真的要就在上面寫依據', wrongAnywhere([...library(), ...catalog()].filter((one) => isNoTrial(one) && one.file !== layers), hasReason)],
  ['自己放進上下緣的', controlsInBars(catalog().filter(isNoTrial), libraryViews)],
  ['底部單獨一顆（NavigationBar.spec.md「動作放哪裡」）', buttonsInTheMiddle(code)],
  ['每一列都會打開的', openedByRows(code)],
  [`看不見、也沒有比過的，寫進 ${layers}（Layout.spec.md「看不見的東西」）`, unseenAlone(library(), recorder(), layersPage())],
  ['自己選樣子的清單（List.spec.md「清單的樣子」）', listStyles(code.filter(isNoTrial), hasProof)],
]
for (const [title, faults] of [['說了在哪裡，沒有量離多遠的（docs/ios-component.md「依據怎麼寫」）', unmeasured], ...inCode]) {
  if (faults.length === 0) continue
  print(`${title}：${faults.length} 處`, faults.map((one) => (typeof one === 'string' ? `  ${one}` : placed(one))))
  process.exitCode = 1
}
