// What a person or an agent really does wrong, once for each thing that a check protects. `account.mjs --measure` makes them one by
// one in a copy of the repository, runs every check and writes down which ones saw it. Two that see the same are candidates
// for one, and a check that sees nothing alone is a candidate to go. A new check brings its own.
//
// Each is: the check that has to see it, what somebody did, the file, and the change.
const tag = 'Sources/AppDesignSystem/Components/Tag/Tag'
const examples = 'Catalog/Catalog/Components/Tag/TagExamples.swift'
const loan = 'Catalog/Catalog/Products/EquipmentLoan/EquipmentDetail.swift'
const add = (more) => (text) => `${text}\n${more}\n`
const put = (from, to) => (text) => text.replace(from, to)
/** Moves or stretches one thing on a recorded screen. */
const frame = (wanted, change) => (text) => {
  const screen = JSON.parse(text)
  const visit = (one) => {
    if (one?.frame && wanted(one)) {
      change(one.frame)
      if (one.size) one.size = one.frame.slice(2)
    }
    for (const next of one?.children ?? []) visit(next)
  }
  for (const part of [screen.system, screen.own].flat()) visit(part)
  return JSON.stringify(screen)
}
/** One more thing in a list that an example shows. */
const inList = (code) => put('            ItemRow("夏天的觀星營", tag: Tag("草稿"))\n', (row) => `${row}            ${code}\n`)
/** One more row on a page of a product. */
const inProduct = (code) => put('                LabeledContent("取件地點", value: item.place.name)\n', (row) => `${row}                ${code}\n`)

export const breakages = [
  ['basis', '一條規則沒有依據', `${tag}.spec.md`, put('## 無障礙\n', '## 無障礙\n\n- 標籤最多四個字，太長就寫短一點。\n')],
  ['basis', '網頁設計系統的字', `${tag}.spec.md`, put('換行，不截斷 |', '換行，不截斷，用 `--layout-space-tight` |')],
  ['basis', '拿掉的東西又回來', examples, inList('Text("99+")')],
  ['basis', '一個範例沒有說 iOS 哪裡做同一件事', `${tag}.spec.md`, put(/\| `neutral` \|.*\n/, '')],
  ['basis', '說了地方，沒有連結也沒有錄影', `${tag}.spec.md`, put(/\[App Store Connect 的版本清單\]\([^)]*\)/, 'App Store Connect 的版本清單')],
  ['basis', '自己選顏色和大小', examples, inList('Text("可借").frame(height: 60).background(Color(.systemGray6))')],
  ['basis', '自己的東西沒有依據', `${tag}.spec.md`, put('| 使用者：分類色 |', '| 比較好看 |')],
  ['basis', '範例的日子是錄影的那一天', examples, inList('Text(Date.now.dayText())')],
  ['basis', '自己排一列', examples, inList('HStack(alignment: .top) { Image(systemName: "bell"); Text("提醒") }')],
  ['basis', '有橫條的清單沒有補兩邊', examples, inList('List { Text("可借") }.safeAreaBar(edge: .bottom) { CommentComposer(text: .constant("")) {} }')],
  ['basis', '底部單獨一顆站在正中間', examples, inList('List {}.toolbar { ToolbarItem(placement: .bottomBar) { Button("登記", systemImage: "plus") {} } }')],
  ['basis', '搜尋離開 iPhone 的底部', examples, inList('List {}.searchable(text: .constant("")).toolbar { ToolbarSpacer(.flexible, placement: .bottomBar); ToolbarItem(placement: .bottomBar) { Button("登記", systemImage: "plus") {} } }')],
  ['basis', '圖示按鈕沒有名稱', loan, inProduct('Button { } label: { Image(systemName: "plus") }')],
  ['basis', '標題列的提示不會出現', loan, put('.toolbar {\n', (line) => `${line}                ToolbarItem { Button("取件地點", systemImage: "mappin.and.ellipse") {}.popoverTip(tip) }\n`)],
  ['basis', '滑得到的，長按沒有', 'Catalog/Catalog/Components/List/ListExamples.swift', put(/ +\.contextMenu \{ QueueButton.*\n/, '')],
  ['basis', '選了沒有說給旁白', loan, inProduct('Button { } label: { Label("鏡頭", systemImage: item.isLent ? "checkmark.circle.fill" : "circle") }')],
  ['basis', '照片跟著反轉顏色', 'Sources/AppDesignSystem/Components/Avatar/Avatar.swift', put('.accessibilityIgnoresInvertColors()', '')],
  ['basis', '換了 iOS，壞掉的地方沒有再看過', 'scripts/ios/ios-version', () => '99.0\n'],
  ['basis', 'iOS 壞掉的地方，使用者還沒有決定', 'Catalog/Catalog/Components/IOSFaults/IOSFaults.examples.json', put(/"chosen-rows"(?=\s*\])/, '')],
  ['basis', '跟 iOS 不一樣，沒有說是哪裡壞掉', 'Sources/AppDesignSystem/Components/RichText/RichText.spec.md', put('iOS 壞掉：iosfaults-chinese-italic', '從 iOS 推導：`italic`')],
  ['measured', 'iOS 修好了，我們的做法還在', 'build/recordings/iosfaults-swipe-question/standard.json', 'build/recordings/iosfaults-swipe-question-ours/standard.json'],
  ['look', '錄到的字往下掉了 6', 'build/recordings/itemrow-lines/standard.json', frame(({ type }) => type === 'Text', (at) => { at[1] += 6 })],
  ['look', '一列裡的標籤沒有寫完', 'build/recordings/itemrow-lines/standard.json', frame(({ type, label }) => type === 'Text' && label === '可借用', (at) => { at[2] -= 12 })],
  ['look', '從右到左時，字還是從左邊開始', 'build/recordings/layout-rows-top-rtl/standard.json', frame(({ type, label }) => type === 'Text' && label.startsWith('星期六'), (at) => { at[0] = 42 })],
  ['states', '一個元件開始看自己多寬', `${tag}.swift`, put('            .specContent()\n', (line) => `${line}            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in }\n`)],
  ['measured', '我們的比 iOS 高了 4', 'build/recordings/tag-token/standard.json', frame(({ facts }) => facts?.name === 'Tag', (at) => { at[3] += 4 })],
  ['measured', '規格寫的跟量到的不一樣', `${tag}.spec.md`, put('| 4，字放大時不變 |', '| 6，字放大時不變 |')],
  ['measured', '規格說的快測試沒有', 'Sources/AppDesignSystem/Components/PermissionRequest/PermissionRequest.spec.md', put('測試：testSentenceHasItsRoom', '測試：testSentenceHasRoom')],
  ['measured', '規格說的實測沒有', `${tag}.spec.md`, put('實測：tag-corner |', '實測：tag-corners |')],
  ['pairs', '我們的圖換成了別的', 'build/recordings/rating-rows/standard.png', 'build/recordings/tag-token/standard.png'],
  ['look', '一張卡片的字擠成一條', 'build/recordings/itemrow-lines/standard.json', frame(({ type }) => type === 'Text', (at) => { at[2] = 4 })],
  ['look', '一張卡片低了 8', 'build/recordings/button-levels/standard.json', frame(({ frame: [, y, , height] }) => y >= 430 && height < 200, (at) => { at[1] += 8 })],
  ['look', '同一列在下一步高了 40', 'build/recordings/equipment-loan-borrow/borrowed.json', frame(({ type, frame: [, y] }) => type === 'Cell' && y > 130, (at) => { at[3] += 40 })],
  ['look', '打開的那一列低了 33，底沒有跟著', 'build/recordings/equipment-loan-borrow-ipad/landscape.json', frame(({ frame: [x, y] }) => x < 320 && y > 180, (at) => { at[1] += 33 })],
  ['look', '點了一列，留在同一頁', 'build/recordings/equipment-loan-borrow/detail.json', 'build/recordings/equipment-loan-borrow/list.json'],
  ['look', '深色的開關不在一條線', 'build/recordings/settings-overview/dark.json', frame(({ type, value, frame: [, y, width] }) => type === 'Toggle' && value && width < 80 && y > 500, (at) => { at[0] -= 43 })],
  ['check-app', '產品裡自己的字級', loan, inProduct('Text("可借").font(.system(size: 13))')],
  ['basis', '產品沒有人要求的底色', loan, inProduct('Text("可借").listRowBackground(Color.yellow)')],
  ['check-app', '產品照著網頁做', loan, inProduct(`Text("可借") // As on ${'the'} web.`)],
  ['basis', '看裝置種類決定怎麼排', loan, inProduct('if UIDevice.current.userInterfaceIdiom == .pad { Text("可借") }')],
  ['check-app', '打開時的流程沒有走過', 'Catalog/Catalog/Products/EquipmentLoan/equipment-loan-borrow.flow.json', put('    "duo",\n', '')],
  ['check-app', '元件沒有的參數', examples, inList('Tag("草稿", systemName: "pencil")')],
  ['check-app', '改外觀的寫法，規格沒有教過', loan, inProduct('Text("可借").blur(radius: 1)')],
  ['check-app', '流程少了說明', 'Catalog/Catalog/Products/EquipmentLoan/equipment-loan-borrow.flow.json', (text) => text.replace(/"detail": "[^"]*"/, '"detail": ""')],
  ['check-app', '沒有人寫過的元件', examples, inList('EmptyTag("草稿")')],
  ['check-app', '範例自己記摺起來看哪一欄', 'Catalog/Catalog/Components/Layout/LayoutExamples.swift', put('$rows.column', '$column')],
  ['clean', '同一個判斷又自己寫一次', 'Catalog/Catalog/Components/Toggle/ToggleExamples.swift', put('$chosen.holds(day)', 'Binding { chosen.contains(day) } set: { if $0 { chosen.insert(day) } else { chosen.remove(day) } }')],
  ['clean', '同一句話寫在兩份規格', `${tag}.spec.md`, add('- 做清單的人，看這一組會放哪種東西，不看現在有幾個字。')],
  ['clean', '說的檔案不存在', 'docs/ios-component.md', put('scripts/ios/', 'scripts/ios-')],
  ['clean', '規則多了一條，沒有人問過', 'governance/overlay.md', add('- 新的元件先給兩個人看過，再開始寫。')],
  ['clean', '看過以後又改了', 'scripts/ios/read.json', (text) => JSON.stringify({ ...JSON.parse(text), Tag: { reader: 'A', commit: '1238180', sign: '', wrong: 0 } })],
  ['clean', '沒有人用的 Swift', `${tag}.swift`, add('func widestTag() -> CGFloat { 320 }')],
  ['clean', '試驗留了下來', examples, inList(`Text("可借") // ${'TO'}DO: smaller`)],
  ['clean', '沒有人叫的工具', `scripts/ios/${'try'}-again.mjs`, () => 'console.log(1)\n'],
  ['tools', '有人改了產生的顏色', 'Sources/AppDesignSystem/Colors/ColorToken+Generated.swift', put(/P3\(\d+\.\d+/, 'P3(0.123')],
  ['clean', '規格的圖沒有了', `${tag}.spec.md`, put('# Tag\n', '# Tag\n\n![標籤](tag.svg)\n')],
  ['clean', '兩個 Swift 型別同名', `${tag}.swift`, add('struct RowLayout {}')],
  ['clean', '沒有合完', `${tag}.spec.md`, add('<<<<<<< HEAD')],
  ['private', '私人的詞彙', examples, inList('Text("quietly private words")')],
  ['tools', 'Mac 少了東西時不再說', 'scripts/ios/on-mac.sh', put('is missing, or not chosen', 'is not right')],
  ['tools', '改了程式，不再重錄', 'scripts/ios/plan-recordings.mjs', put(".digest('hex').slice(0, 16)", ".digest('hex').slice(0, 0)")],
  ['clean', '規格不再提的範例還留著', 'Sources/AppDesignSystem/Components/Settings/Settings.spec.md', put('| 1. 帳號 |', '| 1. 個人 |')],
  ['clean', '一張圖沒有說從哪裡來', 'Catalog/Catalog/Components/Photo/bench.jpg', () => '\0\x01'],
  ['tools', '認不得用了哪些元件', 'scripts/ios/used-components.mjs', put('ofText: (text) => named(', 'ofText: () => named([]) ?? (')],
]
