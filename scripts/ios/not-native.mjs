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
import { appsAnywhere, appsInBrackets } from './job-table.mjs'
import { codeOf, components, recordings } from './definitions.mjs'
import { isDistance, measureAll, readMeasures } from './measures.mjs'
import { root, specs } from './project.mjs'
import { hasProof, hasScreen } from './proofs.mjs'
import { dayAndTimeJoined, distance, faultsInSwift, symbolsOf, unseenAlone } from './swift-rules.mjs'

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
/** All of ours that somebody sees or copies. Of a file with examples only what stands on a page as their code. */
const ours = once(() => {
  const examples = components.flatMap((set) => set.examples.filter((one) => !isProof(set, one) && set.component !== faultSet)
    .map((one) => codeOf(`${set.component.toLowerCase()}-${one.id}`))).join('\n')
  return swift().filter((one) => isNoTrial(one) && one.file !== layers && !one.file.startsWith('Sources/SpecRecorder'))
    .map((one) => (one.file.startsWith('Catalog/Catalog/Components/') ? { ...one, isShown: (block) => examples.includes(block) } : one))
})

/** Where everything that nobody sees stands beside the same thing without it. This is the only list. */
const layers = 'Catalog/Catalog/Components/Layout/Layers.swift'
const layersPage = () => readFileSync(join(root, layers), 'utf8')
const recorder = () => swift().filter(({ file }) => file.startsWith('Sources/SpecRecorder/'))

/** What the specification of the button has a rule for, with its basis. */
const symbols = symbolsOf(readFileSync(join(specs, 'Icon/Icon.spec.md'), 'utf8'))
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

/** Swift as it should be: no rule says anything. `known` is the name of a measure. */
const rightCode = (known, { page, image, inView, picker, composer, atEnd, plus, small, bySize }) => [
  // Beside each other.
  'HStack { Text("名稱"); Image(systemName: "star") }', 'VStack(alignment: .leading) { Text("名稱") }', '// HStack(alignment: .top)\nText("HStack(alignment: .top)")', `// As the dots of iOS: \`${known}\`.\nHStack(alignment: .top) { Text("名稱") }`,
  'List {\n    HStack { Button("好") {} }\n}', 'Text("名稱").alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }', 'struct Hill {\n    var body: some View { Ellipse().offset(y: 3) }\n}',
  `// As the welcome of iOS: \`${known}\`.\nHStack(alignment: .top) {\n    Image(systemName: "star")\n        .padding(.top, 2)\n    Text("名稱")\n}`, 'List {\n    ItemRow("名稱") { Avatar(person) }\n}\nHStack { Text("名稱") }',
  // What a row says to its list, last.
  'Text("名稱")\n    .toolbar(removing: .title)\n    // 使用者：狀態色\n    .listRowBackground(Color.yellow)', 'Text("名稱").alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }.padding()', 'List {\n    Head()\n    Text("名稱")\n}\n.toolbar { }',
  'struct Head: View {\n    // 使用者：狀態色\n    var body: some View { Text("名稱").listRowBackground(Color.yellow) }\n    func small() -> Self { self }\n}\nHead { Text("名稱") } actions: { Button("好") {} }.small()',
  // 還原.
  'List {}\n    .undoButton($undos)', 'List {}\n    .undoButton($undos) {\n        ToolbarItem(placement: .topBarTrailing) { ShareLink(item: link) }\n        ToolbarItem(placement: .confirmationAction) { Button("好") {} }\n    }',
  'NavigationStack { List {}.toolbar { ToolbarItem { ShareLink(item: link) } } }\n    .sheet(isPresented: $isShown) { List {}.undoButton($undos) }',
  'var page: some View {\nList {}.toolbar(removing: .search).undoButton($undos) { bar }\n}\nvar bar: some ToolbarContent {\n    ToolbarItem(id: "share", placement: .topBarTrailing) { share }\n}',
  // Bars and lists.
  page('.segmentedBar { Picker("", selection: $page) {} }'), `List { row }.columnMargins()\n    .navigationTitle("留言")\n    ${composer}`, 'List(items) { row($0) }\n    .filterBar { Toggle("可借用", isOn: $isOn) }', `ScrollView {}${composer}`,
  'ScrollView {}.safeAreaBar(edge: .bottom) {\n  if canWrite { composer }\n}\nvar composer: some View { CommentComposer(text: $text) {} }', 'List { row }.overlay(alignment: .bottom) { Text("3件") }',
  ...[`${atEnd}${plus}`, 'ToolbarItem(placement: .bottomBar) { Text("剛剛更新") }', 'ToolbarItem { Button("登記") {} }', 'ToolbarItemGroup(placement: .bottomBar) { first\nsecond }'].map((inner) => page(`.toolbar {\n${inner}\n}`)),
  page(`.searchable(text: $query).toolbar {\nif isPhone { DefaultToolbarItem(kind: .search, placement: .bottomBar) }\n${atEnd}${plus}\n}`), page(`.toolbar {\n${atEnd}${plus}\n}`) + page('.searchable(text: $query)'),
  'List {\n  Section { Button("加入") {}.sheet(isPresented: $adds) {} }.headerProminence(.increased)\n}\n.sheet(isPresented: $adds) {}',
  // Values, menus and questions.
  ...['Menu("排序")', 'ToolbarTitleMenu', 'Row().contextMenu'].map((menu) => `${menu} {\n  ${picker}\n}`), `${picker} currentValueLabel: { Text("最新") }`, 'LabeledContent("狀態") { Text("可借") }',
  'Menu("更多") {\n    Button("分享") {}\n    Section { Button("刪除", role: .destructive) { asks = true } }\n}', 'row.swipeActions {\n    Button("刪除", role: .destructive) { asks = true }\n    Button("搬移⋯") {}\n}',
  'list.confirmationDialog("要刪除嗎？", isPresented: Binding { asks } set: { asks = $0 }) {\n    Button("刪除", role: .destructive) { store.delete(id) }\n}',
  'Picker("狀態", selection: $state) {\n    Text("全部").tag(nil)\n    Text("是").tag(true)\n    Text("否").tag(false)\n}', 'TextField("天數", value: $days, format: .number)\n    .keyboardType(.numberPad)',
  // How something looks, and what it says.
  'Button("借") {}\n    .buttonStyle(.glassProminent)', 'Text("可借").foregroundStyle(.tint)', '// The HIG: "Use a small size where the space is tight and limited."\nBadge().controlSize(.small)', 'Text("可借").font(.headline)',
  `struct Page: View {\n    ItemHeader("投影機")\n    NavigationStack {}\n${small}\n}`, '// 使用者：狀態色\nNotice().listRowBackground(Color.yellow)', 'Text(value).lineLimit(1)', 'Text("可借").foregroundStyle(dark ? .white : .black)',
  '// The disc is 18 wide in Messages, “The number stays the same with larger text”.\nMark()\n    .font(.system(size: 18))', 'Tab("喜好項目", systemImage: "star") {}', 'Text("無法載入器材")',
  // What it says of itself in two places, and what somebody wrote.
  'Button("分享報名連結", systemImage: "square.and.arrow.up") {}', 'Label("通知", systemImage: "bell.badge")', 'Button("傳送驗證碼", systemImage: "checkmark", role: .confirm) {}', 'TextField("電子郵件", text: $email).textContentType(.username)', 'SecureField("密碼", text: $password)',
  'Text(light > 0 ? "偏暖" : light < 0 ? "偏冷" : "標準")', 'ProgressView(value: 32, total: 50) { Text("50張裡的第32張") }', 'ProgressView(value: 0.4) { Text("還有12張，大約2分鐘") }', 'Stepper(value: $copies, in: 1...500) { NumberFieldRow("傳單", value: $copies) }', 'Stepper("每場", value: $minutes, in: 30...180, step: 15)',
  'enum Scope { case all, mine }\n@State private var scope = Scope.all\nlist.searchScopes($scope) {}', 'do { try save() } catch { failure = "無法儲存。請再試一次。" }', 'case .offline: .offline', 'Chart { BarMark(x: day, y: loans) }.chartYScale(domain: 0...95)', 'Chart { LineMark(x: day, y: loans) }.chartYScale(domain: 35...95)',
  inView('Form {\n    TextField("用途", text: $purpose)\n    Stepper("天數", value: $days, in: 1...7)\n}.sheetCancelButton(hasChanges: isChanged)\n}\nvar isChanged: Bool { days != 3 || !purpose.isEmpty', '@State private var purpose = ""\n@State private var days = 3'),
  inView('DatePickerRow("開始", selection: $start)\nDatePickerRow("結束", selection: $end, in: start...)'), inView('Text(item.isOverdue ? "已逾期" : "")\nlet isRed = item.isOverdue\nText(due).foregroundStyle(isRed ? Color.red : .primary)'),
  inView(`${image}\n.touchTarget()\n.accessibilityLabel("一顆星")`), inView('if isLarge { button } else { menu }\nif !isLarge { Text("多一行") }', bySize), inView('mark.accessibilityAddTraits(isChosen ? .isSelected : [])', 'let isChosen: Bool'),
]
/** What the rules say of Swift that is wrong: with a line where it matters which. */
const wrongCode = ({ page, image, inView, picker, composer, atEnd, plus, small, bySize }) => ({
  '自己對齊': ['HStack(alignment: .top) { Text("名稱") }', 'let layout = AnyLayout(HStackLayout(alignment: .center))', ['Text("名稱")\n    .alignmentGuide(VerticalAlignment.center) { $0[.top] }', 2], 'Text("名稱").baselineOffset(2)', 'GridRow(alignment: .top) { Text("名稱") }',
    ['Text("名稱")\n    .offset(y: 3)', 2], ['// As the dots of iOS: `nothing-like-this`.\nHStack(alignment: .top) { Text("名稱") }', 2]],
  '自己推開': [['HStack {\n    Image(systemName: "star")\n        .padding(.top, 2)\n    Text("名稱")\n}', 3]],
  '清單裡自己排的一列': [['List {\n    Section("器材") {\n        HStack {\n            Text("名稱")\n            Spacer()\n        }\n    }\n}', 3], ['Form {\n    ForEach(rows) { row in\n        HStack { ItemRow(row.name); Button("好") {} }\n    }\n}', 3],
    ['let layout = isLarge ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())\nreturn List {\n    layout {\n        Text("名稱")\n    }\n}', 3]],
  '清單就看不到它': [['// 使用者：狀態色\nText("名稱").listRowBackground(Color.yellow)\n    .toolbar(removing: .title)', 3], ['Text("名稱").listRowSeparator(.visible)\n    // It says what it is.\n    .spec("Row")', 3],
    ['struct Head: View {\n    // 使用者：狀態色\n    var body: some View { Text("名稱").listRowBackground(Color.yellow) }\n    func small() -> Self { self }\n}\nHead {\n    Text("名稱")\n} actions: {\n    Button("好") {}\n}\n.focused($isWriting)', 11]],
  '在「還原」旁邊': [['List {}\n    .undoButton($undos) {\n        ToolbarItem { ShareLink(item: link) }\n    }', 3], ['List {}\n    .undoButton($undos) {\n        ToolbarItem(placement: .automatic) { ShareLink(item: link) }\n    }', 3],
    ['var page: some View {\nList {}\n    .undoButton($undos) { if isEditing { end } else { bar } }\n}\nvar bar: some ToolbarContent {\n    ToolbarItemGroup { share }\n}', 6], ['var page: some View {\nList {}\n    .undoButton($undos) { End() }\n}\nstruct End: ToolbarContent {\n    var body: some ToolbarContent {\n        ToolbarItem { share }\n    }\n}', 7]],
  '會把「還原」排到最後面': [['var page: some View {\nList {}\n    .toolbar { ToolbarItem(placement: .topBarTrailing) { share } }\n    .undoButton($undos)\n}', 3], ['var page: some View {\nList {}\n    .undoButton($undos)\n    .toolbar { share }\n}', 4]],
  '上下緣只放元件庫的東西': ['ScrollView {}.safeAreaInset(edge: .bottom) { VStack { Button("送出") {} } }', 'ScrollView {}.safeAreaBar(edge: .bottom) { if canWrite { button } }\nvar button: some View { Button("送出") {} }'],
  '捲動時會貼住清單': ['ScrollView {}.safeAreaBar(edge: .top) { CommentComposer(text: $text) {} }'],
  '卡片會太靠邊': [[`List(items, selection: $one) { row($0) }\n    // 最下面\n    ${composer}`, 3], `Form { row }${composer}`, `List { row }\n    ${composer}\n    .columnMargins()`],
  '底部單獨一顆': [[page(`.toolbar {\nif isEditing {\n${plus}\n} else {\n${plus}\n}\n}`), 5]],
  'iPhone 的搜尋會跑到清單上面': [[page(`.searchable(text: $query).toolbar {\n${atEnd}${plus}\n}`), 5]],
  '會蓋住清單最後一列': ['List { row }.overlay(alignment: .bottom) { Button("加入") {} }'],
  '每一列都會打開它': [['Section {\n  row\n} footer: {\n  Text("選填")\n}\n.rows(.fromTop)\n.sheet(isPresented: $adds) {}', 7], 'ForEach(items) { row($0) }.alert("沒有了", isPresented: $asks) {}'],
  '選項有圖示時': [picker, `Menu("排序") {}\n${picker}`],
  '值只寫字': ['LabeledContent("狀態") { Label("可借", systemImage: "circle") }'], '值的顏色和大小': ['LabeledContent("狀態") { Text("可借").font(.headline) }'],
  '由 iOS 決定，要寫依據': ['Button("借") {}\n    .buttonStyle(.plain)', 'List {}\n    .listRowBackground(Color.yellow)', '// It looks better.\nBadge().controlSize(.small)', `struct Page: View {\n    NavigationStack {}\n${small}\n}`, 'Button("借") {}\n    .font(.headline)',
    'Page().navigationBarTitleDisplayMode(.large)', 'Card()\n    .background(Color(.systemGray6))', 'Card().frame(height: 60)', '// 使用者：狀態色都可以\nNotice().listRowBackground(Color.yellow)'],
  '清單的樣子': ['List {}.listStyle(.plain)'],
  '大小寫死了': ['Text("可借").font(.system(size: 13))', 'Text(name).lineLimit(1)', '[GridItem(.fixed(130))]'], '顏色寫死了': ['Text("可借").foregroundStyle(.black)'],
  '寫了跟沒寫一樣': ['row.contentState(.ready)', 'row.padding(.horizontal, 0)'], '每畫一次就是新的一個': ['page.id(UUID())'], '說相反的話': ['Slider(value: $light) {} minimumValueLabel: { Image(systemName: "sun.max") }'],
  '分頁是去哪裡': ['Tab("新增預約", systemImage: "calendar") {}', 'Tab("預約", systemImage: "plus") {}'], '按鈕寫會發生什麼的動詞': ['Button("允許") {}'], '說發生什麼事和怎麼辦': ['Text("載入失敗")'],
  '在選單放最後面': ['Menu("更多") {\n    Button("刪除", role: .destructive) { asks = true }\n    Button("分享") {}\n}'], '滑動時放最外面': ['row.swipeActions {\n    Button("搬移⋯") {}\n    Button("刪除", role: .destructive) { asks = true }\n}'],
  '按一下就刪掉': ['Button("刪除", role: .destructive) { store.delete(id) }'], '開或關用 Toggle': ['Picker("提醒", selection: $reminds) {\n    Text("開").tag(true)\n    Text("關").tag(false)\n}'],
  '要數字鍵盤': ['TextField("天數", value: $days, format: .number)'], '寫 hasChanges': [inView('Form { TextField("用途", text: $purpose) }\n.sheetCancelButton()')],
  '的符號是': ['Label("分享", systemImage: "paperplane")', 'Button("刪除預約", systemImage: "xmark") {}'], '幫忙填': ['TextField("6位數驗證碼", text: $code)\n    .textContentType(.password)', 'TextField("電話", text: $phone)'],
  '字和條件相反': ['Text(light > 0 ? "偏冷" : "標準")'], '會拿掉東西的按鈕': ['Button("歸還", role: .destructive) { asks = true }'], '字和條說的': ['ProgressView(value: 32, total: 100) { Text("50張裡的第32張") }', 'ProgressView(value: 0.4) { Text("已完成60%") }'],
  '要按好幾十下': ['Stepper("每場", value: $minutes, in: 30...180)'], '先找全部': [['enum Scope { case all, mine }\n@State private var scope = Scope.mine\nlist.searchScopes($scope) {}', 2]],
  '沒做成的不見了': ['do { try save() } catch {}', 'try? await store.save(draft)', 'if isLost { notes.removeAll { $0.id == id } }'], '是兩件事': ['case .offline: .failed("無法載入")'], '震動': ['Tap(when: "出錯了", feedback: .success)'],
  '只寫做了什麼': ['Undo("還原歸還") {}'], '帳號在 app 裡': ['Link("刪除帳號", destination: mail)'], '長條從 0': ['Chart { BarMark(x: day, y: loans) }.chartYScale(domain: 35...95)'], '不會翻過來': ['Image(systemName: "chevron.right")'],
  '也寫進 hasChanges': [[inView('Form {\n    TextField("用途", text: $purpose)\n    Stepper("天數", value: $days, in: 1...7)\n}\n.sheetCancelButton(hasChanges: !purpose.isEmpty)', '@State private var purpose = ""\n@State private var days = 3'), 9]],
  '選到開始以前': [inView('DatePickerRow("開始", selection: $start)\nDatePickerRow("結束", selection: $end)')], '只有顏色不一樣': [inView('let isRed = item.isOverdue\nText(due).foregroundStyle(isRed ? Color.red : .primary)')],
  '旁白說不出它是什麼': [inView(`${image}\n.touchTarget()`)], '比手指小': [inView(`${image}\n.accessibilityLabel("一顆星")`)], '旁白聽不到': [inView('mark', 'let isChosen: Bool')], '另一種時也要按得到': [inView('if !isLarge { Button("加入") {} }', bySize)],
})

function selftest() {
  const parts = {
    page: (bar) => `var page: some View {\nList {}\n${bar}\n}`, inView: (code, more = '') => `struct Page: View {\n    ${more}\n    var body: some View {\n${code}\n    }\n}`,
    image: 'Button {\n    choose()\n} label: {\n    Image(systemName: "star").font(.title)\n}', picker: 'Picker("排序", selection: $order) { Label("最新", systemImage: "clock") }', small: '    .navigationBarTitleDisplayMode(.inline)',
    composer: '.safeAreaBar(edge: .bottom) { CommentComposer(text: $text) { send() } }', atEnd: 'ToolbarSpacer(.flexible, placement: .bottomBar)\n', plus: 'ToolbarItem(placement: .bottomBar) {\n  Button("登記") {}\n}',
    bySize: '@Environment(\\.dynamicTypeSize.isAccessibilitySize) private var isLarge',
  }
  const [right, wrong] = [rightCode(readMeasures()[0].id, parts), Object.entries(wrongCode(parts)).flatMap(([fault, all]) => all.map((one) => [fault, ...[one].flat()]))]
  const said = (text) => faultsInSwift([{ file: 'Page.swift', text }], { libraryViews, stylesOfButton, symbols, hasProof, hasReason }).map(({ index, fault }) => `${index + 1} ${fault}`)
  for (const one of right) assert.deepEqual(said(one), [], one)
  for (const [fault, one, line = ''] of wrong) assert.ok(said(one).length === 1 && said(one)[0].startsWith(line) && said(one)[0].includes(fault), `${one}\n\n${fault}: ${said(one).join(' / ') || 'nobody saw it'}`)

  for (const one of ['date.dayText(.numeric, today: today) + " " + date.formatted(date: .omitted, time: .shortened)', '"\\(date.dayText()) \\(date.formatted(date: .omitted, time: .shortened))"']) assert.ok(dayAndTimeJoined.test(one), one)
  for (const one of ['date.dayText(withTime: true)', 'isToday ? date.formatted(date: .omitted, time: .shortened) : date.dayText()', 'date.dayText(.numeric) + "歸還"']) assert.ok(!dayAndTimeJoined.test(one), one)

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
  console.log(`自我檢查：${right.length + compared.length + placed.length + far.length} 種對的沒事，弄壞的 ${wrong.length + neverCompared.length + silent.length + near.length} 種都找到`)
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
const realDay = /\bDate\.now\b|(?<![\w.])Date\(\)/
const linesOf = (pattern) => swift().flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => (pattern.test(line) ? [{ file, index, fault: line.trim() }] : [])))
const unmeasured = placesWithoutDistance(specifications.filter(isWanted), {
  measures: readMeasures(), codeIn: (name) => code.filter(({ file }) => file.includes(`/Components/${name}/`)).map(({ text }) => text).join('\n'),
})
/** What is looked for in all of the code: where the rule stands, and what breaks it. */
const inCode = wanted.length > 0 ? [] : [
  ['借錯的距離（Layout.spec.md「誰到誰」）', borrowedDistances()],
  ['沒有年份的日子，用 dayText()（Writing.spec.md「日子」）', daysWithoutYear(code)],
  ['自己接在一起的日子和時間，用 dayText(withTime: true)（Writing.spec.md「日子」）', linesOf(dayAndTimeJoined)],
  ['範例的日子是錄影的那一天，每錄一次就不一樣：用 SampleData.today', linesOf(realDay).filter(({ file }) => file.startsWith('Catalog/Catalog/'))],
  ['寫 Swift 的規則（swift-rules.mjs）。真的要這樣，上面的註解寫 Apple 的一句話、iosfaults-… 或 iOS 自己這樣做的畫面', faultsInSwift(ours(), { libraryViews, stylesOfButton, symbols, hasProof, hasReason })],
  [`看不見、也沒有比過的，寫進 ${layers}（Layout.spec.md「看不見的東西」）`, unseenAlone(library(), recorder(), layersPage())],
]
for (const [title, faults] of [['說了在哪裡，沒有量離多遠的（docs/ios-component.md「依據怎麼寫」）', unmeasured], ...inCode]) {
  if (faults.length === 0) continue
  print(`${title}：${faults.length} 處`, faults.map((one) => (typeof one === 'string' ? `  ${one}` : placed(one))))
  process.exitCode = 1
}
