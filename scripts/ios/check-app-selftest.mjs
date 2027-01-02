#!/usr/bin/env node
// Proves `app-design-system check`: an app that is right passes, and each thing that it forbids is found when an app has it.
// Proves `app-design-system record` too: with --changed a change asks for the recordings that show it, and for no other. Without a
// Mac it goes to GitHub only when all may see it, costs nothing, and leaves nothing there.
//
//   node scripts/ios/check-app-selftest.mjs
//   node scripts/ios/check-app-selftest.mjs --invent   also breaks every part of a right app, one after the other, and lists what nobody
//                                                      sees. What people did wrong once is in `broken`; this finds what they will do
import assert from 'node:assert/strict'
import { execFile, spawn } from 'node:child_process'
import { once } from 'node:events'
import { chmodSync, cpSync, existsSync, globSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { cpus, tmpdir } from 'node:os'
import { dirname, join, relative, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { promisify } from 'node:util'
import { named } from '../../packaging/cli/product.mjs'
import { bare, faultsInCalls } from './library-calls.mjs'
import { devices } from '../../apps/template/src/ios/graph.ts'
import { codeForProducts, faultsInSwift, linesNotForProducts, lookNotTaught, withoutTaught } from './swift-rules.mjs'

const here = resolve(fileURLToPath(new URL('../..', import.meta.url)))
const check = fileURLToPath(new URL('check-app.mjs', import.meta.url))
const work = mkdtempSync(join(tmpdir(), 'check-app-'))
const app = 'apps/starter'
/** Where an app stands that has the web app of the same product beside it. */
const beside = 'apps/shop/app'
const view = `${app}/Starter/WorkshopRegistration/WorkshopsView.swift`
const plan = `${app}/plan.md`
const custom = `${app}/custom.json`
const project = `${app}/Starter.xcodeproj/project.pbxproj`

const goodPlan = `# 工作坊

## 功能

確認：2027-01-04「可以，就照這兩張表」（保留 2、合併 1、留在網頁 1、自己做 1）

| 功能 | 給誰、為了什麼 | 多常用 | 資料、權限、用字 | 網頁在哪裡 | 別家怎麼走 | 在 iOS |
|---|---|---|---|---|---|---|
| 找工作坊 | 會員，看有哪些場次 | 每週 | 公開 | \`package.json\` | — | 保留 |
| 報名 | 會員，留一個位置 | 每週 | 會員才能報名 | \`package.json\` | 先看內容再報名 | 保留 |
| 取消報名 | 會員，不能來的時候 | 每月 | 只能取消自己的 | \`package.json\` | — | 合併到「報名」 |
| 匯出名單 | 櫃台，活動前一天 | 每月 | 管理員 | \`package.json\` | — | 留在網頁：要接到櫃台的電腦列印 |

## iOS 沒有的

| 功能 | 少了什麼 | 照誰做 | 自己做的話 | 不自己做的話 | 決定 | 量過的 |
|---|---|---|---|---|---|---|
| 找工作坊 | iOS 給 app 的月曆只到日期，沒有一天的時間表 | 「行事曆」的「日」：[檢視行程](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios) | \`ScrollView\` 裡照時間排，旁白和最大字級自己顧 | \`List\` 照時間列出來，看不出中間隔多久 | 自己做：要看得出兩場有沒有撞到 | 整天、有時間、重疊的；大一級的字、深色。iPhone 在模擬器 |

## 畫面

| 畫面 | 功能 | iOS 裡做同一件事的地方 | 從那裡拿的 |
|---|---|---|---|
| \`workshop-registration/list\` | 找工作坊 | 「行事曆」的清單：[檢視行程](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios) | 一列的排法：\`ItemRow\`；兩欄：\`NavigationSplitView\` |
| \`workshop-registration/detail\` | 報名 | 「行事曆」的一個行程：[檢視行程](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios) | 每一項的名稱和值：\`LabeledContent\` |
| \`workshop-registration/registered\` | 報名 | 沒有找到：看過「行事曆」的邀請和「地圖」的訂位 | 下面的按鈕：\`ToolbarItem\` |

## 跟網頁共用

| 什麼 | 正本在哪裡 |
|---|---|
| 主色 | 沒有：網頁用設計系統的藍色 |
| 分類和狀態的顏色 | \`package.json\` |
| 用字 | \`package.json\` |
| 資料和權限 | \`package.json\` |
| 驗證規則 | \`package.json\` |
`
const asked = (more = {}) => JSON.stringify([{ what: '清單的底是黃色', file: 'Starter/WorkshopRegistration/WorkshopsView.swift', code: '.listRowBackground(Color.yellow)', words: '清單的底改成黃色', date: '2026-12-01', ...more }])
const after = (line) => (text) => text.replace('            .navigationTitle("工作坊")', `            .navigationTitle("工作坊")\n${line}`)
const more = (code) => (text) => `${text}\n${code}\n`
const of = (path, change) => ({ [path]: change })
const yellow = of(view, after('            .listRowBackground(Color.yellow)'))

/** What an app may do. */
const right = {
  '範例，還沒有計畫': {},
  '有計畫': of(plan, () => goodPlan),
  '自己做，拿不到 iOS 的圖': of(plan, () => goodPlan.replace('整天、有時間、重疊的；大一級的字、深色。iPhone 在模擬器', '還沒量：封閉網路，拿不到圖')),
  '有計畫，每個功能都有現成的': of(plan, () => goodPlan.replace('、自己做 1', '').replace(/(?<=## iOS 沒有的\n\n)[^]*?(?=\n## 畫面)/, '沒有：每個功能都有現成的元件\n')),
  '有計畫，Apple 也沒有的': of(plan, () => goodPlan.replace(/「行事曆」的「日」：\[[^|]+\)/, 'Apple 也沒有：Google 日曆、Outlook、Notion 日曆都把一天直著排')),
  '使用者要求的': { ...yellow, [custom]: () => asked() },
  '使用者要求的，改了兩行': { ...of(view, after('            .listRowBackground(Color.yellow)\n            .scrollContentBackground(.hidden)')), [custom]: () => asked({ code: ['.listRowBackground(Color.yellow)', '.scrollContentBackground(.hidden)'] }) },
  '數字鍵盤，捲動就收': of(view, more('struct Seats: View { var body: some View { Form { NumberFieldRow("名額", value: $seats) }.scrollDismissesKeyboard(.immediately) } }')),
  '名稱像元件，裡面用了它': of(view, more('struct WorkshopTag: View { var body: some View { Tag("可報名", hue: .green) } }')),
  'Apple 的頁面說的': of(view, after('            // https://developer.apple.com/documentation/swiftui/view/liststyle(_:)\n            .listStyle(.sidebar)')),
  '網頁也讀同一個檔案': of(view, more('// workshops.json, which the web app reads too.')),
  '照規格寫，條件是 app 自己的': of(view, more(`struct Loans: View {
    @State private var isBeside = false
    var body: some View {
        List { LoanRow().contextMenu { LoanRow() }.swipeActions { LoanRow().tint(.red) } }
            .navigationBarTitleDisplayMode(isBeside && UIDevice.current.userInterfaceIdiom == .pad ? .inline : .automatic)
            .toolbar {
                if isBeside, UIDevice.current.userInterfaceIdiom == .phone {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                }
            }
    }
}
struct LoanRow: View { var body: some View { SignInWithAppleButton(.signIn, onRequest: ask, onCompletion: finish).clipShape(.capsule) } }`)),
  '一行宣告好幾個': of(view, more(`enum Sizes: String {
    case narrow = "n", roomy = "r"
    static let row: CGFloat = 1, widestRow = 2.5
}
struct Steps { let near, halfway, far: CGFloat }
func all(_ steps: Steps) -> [CGFloat] { [Sizes.widestRow, steps.halfway, CGFloat(Sizes.roomy.rawValue.count)] }`)),
  '只是傳下去，不改外觀': of(view, more(`struct Loan: View {
    let isLate: Bool
    private var words: AnyShapeStyle { isLate ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary) }
    var body: some View { Group { if isLate { Text("逾期") } else { Text("已借出") } }.foregroundStyle(words) }
}
struct Place: LayoutValueKey { static let defaultValue: CGFloat = 0 }
func asWide(as proposal: ProposedViewSize) -> ProposedViewSize { ProposedViewSize(width: proposal.width, height: nil) }`)),
  '顏色照設計系統的名稱': of(view, more('/// The name of each colour is the one\n/// of the design system, such as deep-orange.\nlet a = 1 // 分類色的名稱照設計系統。')),
  '狀態的顏色': of(view, more('struct Rest: View { var body: some View { ProgressView(value: 0.4).tint(ColorToken.warning.color) } }')),
}
const swift = (code) => of(view, more(code))
const planWith = (from, to) => of(plan, () => {
  assert.ok(goodPlan.includes(from), from)
  return goodPlan.replace(from, to)
})
const words = `${app}/Starter/words.json`
const settings = `${app}/app-design-system.json`
const web = 'node_modules/@qijenchen/design-system'
/** The design system in another version, and with this file changed. */
const webIn = (version, file, change) => ({ ...of(`${web}/package.json`, (text) => JSON.stringify({ ...JSON.parse(text), version })), ...(file && of(`${web}/src/tokens/${file}`, change)) })
const bluer = (text) => text.replace('oklch(0.54 0.22 258)', 'oklch(0.50 0.22 258)')
const withTeal = (text) => text.replace("'magenta',\n] as const", "'magenta',\n  'teal',\n] as const").replace(/^  magenta: (.*)$/gm, '$&\n  teal: $1')
const shared = (text) => ({ ...planWith('| 用字 | `package.json` |', `| 用字 | \`${words}\` |`), [words]: () => text })
Object.assign(right, {
  '設計系統升級了，顏色沒變': webIn('9.9.9', 'color/primitives.css', (text) => text.replace('--color-blue-6:  oklch(0.54 0.22 258)', '--blue: oklch(0.54  0.22 258);\n  --color-blue-6: var(--blue)')),
  '網頁也讀那份用字': { ...shared('{ "status": "deep-orange" }'), 'apps/web/src/words.ts': () => "import words from '../../starter/Starter/words.json'" },
})
/** What nobody in the product can repair is said, and stops nobody. */
const said = {
  '網頁改了一個顏色': [webIn('9.9.9', 'color/primitives.css', bluer), /下一版元件庫會帶上，這裡不用改：1\n  --color-blue-6（淺色）｜oklch\(0\.54 0\.22 258\) → oklch\(0\.50 0\.22 258\)。iOS 用它的：AccentColor、info、infoText、/],
  '網頁比較舊，顏色不一樣': [webIn('0.0.1', 'color/primitives.css', bluer), /跑 npm run sync-all -- --apply --to \d/],
  '網頁多了一個分類色': [webIn('9.9.9', 'categorical-color.ts', withTeal), /分類色 teal｜網頁多了/],
  '網頁的顏色換了地方': [webIn('9.9.9', 'categorical-color.ts', () => '\n'), /沒有比對網頁的顏色/],
}
/** A part that the app draws itself, and its file as the plan names it. */
const ownFile = 'Starter/Rooms/HoursView.swift'
const drawn = (code, named = ownFile) => ({ ...of(`${app}/${ownFile}`, () => `import SwiftUI\n${code}\n`), ...planWith('旁白和最大字級自己顧 |', `旁白和最大字級自己顧：\`${named}\` |`) })
const hour = 'struct HoursView: View { var body: some View { VStack(spacing: 12) { Text("9:00").font(.caption2) }.background(.tint, in: .rect(cornerRadius: 4)) } }'
Object.assign(right, { '自己做的，自己留距離和圓角': drawn(hour) })

/** What it may not do, and what the check says then. The rules of `faultsInSwift` have theirs in basis.mjs; here some show that a product gets them. */
const broken = {
  '自己的距離': [swift('let a = VStack(spacing: 12) {}'), /距離由 iOS/],
  '自己的邊距': [swift('let a = Text("a").padding(16)'), /距離由 iOS/],
  '自己的顏色': [swift('let a = Color(red: 1, green: 0, blue: 0)'), /顏色用/],
  '自己的字級': [swift('let a = Font.system(size: 13)'), /文字樣式/],
  '自己的圓角': [swift('let a = Text("a").background(.blue, in: .rect(cornerRadius: 8))'), /卡片、圓角/],
  '規格給別的東西的寫法': [swift('let a = Text("a").clipShape(.capsule)'), /卡片、圓角/],
  '元件裡面的寫法': [swift('let a = Button("借用") {}.controlSize(.small)'), /控制項的樣子/],
  // Each half stands in a specification, and the keys are in a view of their own.
  '數字鍵盤收不起來': [swift('struct Code: View { var body: some View { Form { CodeRow() } } }\nstruct CodeRow: View { var body: some View { TextField("驗證碼", text: $code).keyboardType(.numberPad) } }'), /數字鍵盤沒有收起來的鍵/],
  '底部有橫條，清單兩邊沒有補': [swift('struct Loans: View { var body: some View { List { Text("相機") }.safeAreaBar(edge: .bottom) { Button("借用") {} } } }'), /卡片會太靠邊/],
  '改 iOS 的外觀': [swift('func a() { UINavigationBar.appearance().tintColor = .red }'), /控制項的樣子/],
  '沒有人寫過的元件': [swift('struct Empty: View { var body: some View { EmptySelection("未選取") } }'), /沒有「EmptySelection」/],
  '測試裡沒有人寫過的': [of(`${app}/StarterUITests/LoanTests.swift`, () => 'func open(_ app: XCUIApplication) { app.buttons.firstMatch.tapp() }\n'), /沒有「\.tapp」/],
  '少排一欄': [swift('var visibility = NavigationSplitViewVisibility.automatic'), /少排一欄/],
  '自己打開第一筆': [swift('func open() {\n  if width == .regular, picked == nil {\n    picked = rooms.first?.id\n  }\n}'), /RowSelection/],
  '自己打開第一筆，先離開': [swift('func open() {\n  guard picked == nil, width == .regular else { return }\n  picked = rooms[0].id\n}'), /RowSelection/],
  '自己打開第一筆，一層一層問': [swift('func open() {\n  if width == .regular {\n    if picked == nil { picked = rooms.first?.id }\n  }\n}'), /RowSelection/],
  '自己打開第一筆，窄的先離開': [swift('func open() {\n  guard width == .regular else { return }\n  if picked == nil { picked = rooms.first?.id }\n}'), /RowSelection/],
  '自己記摺起來看哪一欄': [swift('struct Rooms: View { var body: some View { NavigationSplitView(preferredCompactColumn: $column) { Text("a") } detail: { Text("b") } } }'), /RowSelection/],
  '標題列的照片包進 Label': [swift('let a = Label { Text("a") } icon: { Avatar(.name("a"), size: .bar) }'), /包進 `Label`/],
  '網頁做的流程圖': [of(`${app}/flows/loan.story.tsx`, () => 'export const Loan = () => null\n'), /用網頁做的畫面[^]*loan\.story\.tsx/],
  '網頁包成 app': [swift('let a = WebView(url: address)'), /4\.2/],
  '重做元件': [swift('struct Avatar: View { var body: some View { Circle() } }'), /元件庫有 `Avatar`/],
  '重做元件，換個名稱': [swift('struct StatusTag: View { var body: some View { Text("可報名") } }'), /元件庫有 `Tag`/],
  '註解拿網頁當理由': [swift('// Same as the web: the card of the DataTable.\nlet a = 1'), /不是 iOS app 長這樣的理由/],
  '註解拿網頁的 token 當理由': [swift('let a = 1 // --layout-space-loose'), /不是 iOS app 長這樣的理由/],
  '顏色的名稱以外也照設計系統': [swift('// Colour names and corners come from the design system.\nlet a = 1'), /不是 iOS app 長這樣的理由：design system/],
  '名字的顏色照設計系統': [swift('let a = 1 // 名字的顏色跟設計系統一樣'), /不是 iOS app 長這樣的理由：設計系統/],
  '自己排的版面': [swift('struct Flow: Layout, Sendable {}'), /`Layout` 會改外觀/],
  '包起來的漸層': [swift('let a = AnyShapeStyle(.linearGradient(colors: [.red], startPoint: .top, endPoint: .bottom))'), /`\.linearGradient` 會改外觀/],
  '包起來的顏色漸層': [swift('let a = AnyShapeStyle(Color.red.gradient)'), /`\.gradient` 會改外觀/],
  '一行好幾個，這一個沒有宣告': [swift('enum Sizes { static let row: CGFloat = 1, other = min(row, widestRow) }\nlet a = Sizes.widestRow'), /沒有「\.widestRow」/],
  '元件沒有的參數': [swift('let a = Tag("額滿", color: .orange)'), /Tag\(…\) 沒有「color:」/],
  '沒有人要求的': [yellow, /在那一行上面加 `\/\/ https:\/\/developer\.apple\.com[^]*底色、邊距和距離由 iOS 決定/],
  '要求少了原話': [{ ...yellow, [custom]: () => asked({ words: '' }) }, /少了 words/],
  '要求的日子不對': [{ ...yellow, [custom]: () => asked({ date: '1月4日' }) }, /date 是/],
  '同一句原話抄了兩次': [{ ...of(view, after('            .listRowBackground(Color.yellow)\n            .scrollContentBackground(.hidden)')), [custom]: () => JSON.stringify(['.listRowBackground(Color.yellow)', '.scrollContentBackground(.hidden)'].flatMap((code) => JSON.parse(asked({ code })))) }, /同一句話、同一個檔案：合成一項/],
  '要求的已經拿掉': [of(custom, () => asked()), /沒有這一行/],
  '要求寫得太寬': [{ ...yellow, [custom]: () => asked({ code: '.listRowBackground' }) }, /底色、邊距和距離由 iOS 決定/],
  'custom.json 壞掉': [of(custom, () => '{'), /讀不到/],
  'iPhone Duo：看裝置排版': [swift('let a = UIDevice.current.userInterfaceIdiom == .pad'), /照這一塊有多寬/],
  'iPhone Duo：沒有走過': [of(`${app}/Starter/WorkshopRegistration/workshop-registration.flow.json`, (text) => text.replace(', "duo-folded"', '')), /沒有在 duo-folded 上走過/],
  'app 搬過，專案還指到舊的地方': [of(project, (text) => text.replace('../../', '../../../')), /relativePath 指到/],
  '沒有計畫': [of(`${app}/Starter/loan.flow.json`, () => JSON.stringify({ title: '借器材', product: '器材', start: 'list', devices: ['ipad', 'duo', 'duo-folded'], nodes: { list: { title: '清單', detail: '清單。' } }, journeys: [{ id: 'look', title: '看清單', goal: '看到清單。', path: ['list'] }] })), /沒有 apps\/starter\/plan\.md/],
  '沒有人確認': [planWith('確認：2027-01-04「可以，就照這兩張表」（保留 2、合併 1、留在網頁 1、自己做 1）', ''), /還沒有人確認/],
  '確認以後改過': [planWith('| 留在網頁：要接到櫃台的電腦列印 |', '| 以後做：先做會員的 |'), /改過的要使用者再看一次/],
  '自己做的改成不做': [planWith('| 自己做：要看得出兩場有沒有撞到 |', '| 用 iOS 有的：清單就夠了 |'), /改過的要使用者再看一次/],
  '沒說 iOS 少了什麼': [planWith(/\n## iOS 沒有的[^]*?(?=\n## 畫面)/.exec(goodPlan)[0], ''), /沒有「## iOS 沒有的」這一段/],
  'iOS 沒有就不做，沒有給使用者選': [planWith('| 留在網頁：要接到櫃台的電腦列印 |', '| 以後做：iOS 沒有給 app 用的列印名單 |'), /讓使用者選要不要自己做/],
  '自己做，沒說照誰': [planWith('「行事曆」的「日」：[檢視行程](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios)', '自己想的'), /三個以上做得最好的產品/],
  '自己做，只看一家': [planWith('「行事曆」的「日」：[檢視行程](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios)', 'Apple 也沒有：Google 日曆'), /三個以上做得最好的產品/],
  '自己做，沒說用什麼排': [planWith('\`ScrollView\` 裡照時間排，', '照時間排，'), /用哪些 iOS 或元件庫的元件排/],
  '自己做，沒說量過什麼': [planWith('整天、有時間、重疊的；大一級的字、深色。iPhone 在模擬器', '—'), /沒寫：量過的/],
  '自己做的，檔名寫錯': [drawn('let a = 1', 'Starter/Rooms/Hours.swift'), /沒有這個檔案：apps\/starter\/Starter\/Rooms\/Hours\.swift/],
  '自己做的，顏色還是要照規則': [drawn('let a = Color(red: 1, green: 0, blue: 0)'), /顏色用/],
  '自己做的，字還是要會變大': [drawn('let a = Font.system(size: 13)'), /大小寫死了/],
  '不做了，檔名還留著': [{ ...drawn('let a = VStack(spacing: 12) {}'), [plan]: () => drawn('')[plan]().replace('| 自己做：', '| 用 iOS 有的：').replace('、自己做 1', '、用 iOS 有的 1') }, /距離由 iOS/],
  '沒說不自己做會怎樣': [planWith('\`List\` 照時間列出來，看不出中間隔多久', '—'), /沒寫：不自己做的話/],
  '自己做，功能說留在網頁': [planWith('\n| 找工作坊 | iOS 給', '\n| 匯出名單 | iOS 給'), /這裡要做，「功能」那張表是「留在網頁」/],
  '沒有決定要不要自己做': [planWith('| 自己做：要看得出兩場有沒有撞到 |', '| 再看看 |'), /決定是：自己做/],
  '沒有決定': [planWith('| 合併到「報名」 |', '| 不知道 |'), /在 iOS 是/],
  '合併到沒有的': [planWith('合併到「報名」', '合併到「借用」'), /表裡沒有這一個/],
  '少了一欄的字': [planWith('| 每月 | 管理員 |', '|  | 管理員 |'), /沒寫：多常用/],
  '保留了卻沒做': [planWith('| 合併到「報名」 |', '| 保留 |'), /沒有一個畫面做它/],
  '畫面不在表裡': [planWith(/.*\/registered.*\n/.exec(goodPlan)[0], ''), /registered｜不在/],
  '表裡的畫面沒有': [planWith('workshop-registration/registered', 'workshop-registration/done'), /沒有流程走到它/],
  '沒說 iOS 哪裡': [planWith('沒有找到：看過「行事曆」的邀請和「地圖」的訂位', '「行事曆」'), /要有 Apple 那一頁的連結/],
  '沒說用哪個元件': [planWith('；兩欄：`NavigationSplitView`', '；兩欄'), /每一樣都要寫出用哪個元件/],
  '畫面拿網頁當理由': [planWith('每一項的名稱和值：`LabeledContent`', '每一項的名稱和值，跟網頁一樣：`LabeledContent`'), /不是 iOS app 長這樣的理由/],
  '畫面拿網頁的元件': [planWith('每一項的名稱和值：`LabeledContent`', '每一項的名稱和值：`DescriptionList`'), /DescriptionList/],
  '沒寫共用的': [planWith('| 驗證規則 | `package.json` |\n', ''), /沒寫「驗證規則」/],
  '共用的檔案網頁沒有讀': [shared('{}'), /網頁沒有讀 apps\/starter\/Starter\/words\.json/],
  '沒有的分類色': [of(words, () => '{ "hue": "pink" }'), /`Hue` 沒有這些分類色[^]*words\.json｜pink/],
  '網頁剛多的分類色': [{ ...webIn('9.9.9', 'categorical-color.ts', withTeal), [words]: () => '{ "status": ["teal"] }' }, /`Hue` 沒有這些分類色[^]*words\.json｜teal/],
  '只升了元件庫': [of(settings, (text) => JSON.stringify({ ...JSON.parse(text), version: '0.0.1' })), /版本不一樣：1\n  元件庫是 [\d.]+，範本來的檔案是 0\.0\.1 的。跑 npm exec --package=.* -- app-design-system-update$/m],
  '只升了圖片': [{ [`${web.replace('design-system', 'app-design-system-pictures')}/package.json`]: () => '{ "version": "9.9.9" }', [`${web.replace('design-system', 'app-design-system-pictures')}/components.json`]: () => '{}' }, /圖片套件是 9\.9\.9。跑 npm exec --package=@qijenchen\/app-design-system@9\.9\.9 /],
  '共用的檔案沒有': [planWith('| 用字 | `package.json` |', '| 用字 | `packages/words.json` |'), /沒有這個檔案/],
}

/** Calls of the library that do not compile, and why. */
const calls = {
  '@MainActor final class Store {\n  var items = seeds.map(Store.made)\n  private static func made(_ seed: Seed) -> Item { Item(seed) }\n}': /不能只傳名稱/,
  'Tag("額滿", color: .orange)': /沒有「color:」/,
  'Tag("額滿", hue: .teal)': /「hue:」沒有 \.teal/,
  'let a = Hue.teal': /Hue 沒有 \.teal/,
  'let a = ColorToken.brand.color': /ColorToken 沒有 \.brand/,
  'Tag(hue: .green)': /少了「_:」/,
  'Avatar(.symbol("leaf"), hue: .green)': /沒有「hue:」/,
  'Avatar(.icon("leaf"))': /沒有 \.icon/,
  'Avatar(.name("林語安"), size: .row, shape: .person)': /「shape:」的順序不對/,
  'RelativeDatePicker("到期日")': /少了/,
  'SelectionList(items, limit: 3) { Text($0.name) }': /少了「selection:」/,
  'SelectionSource.tree(items) { true }': /少了「children:」/,
  'let a = VStack { Text("一") ': /「\{」沒有成對/,
  'let a = [Text("一"), Text("二"))': /「\[」沒有成對/,
  'let a = Text("二 \\(b ? "三" : "四") {")\nTag("五", tint: .red)': /沒有「tint:」/,
}
/** Names that nobody made. In the last one another library is imported, and nobody here knows its names. */
const nobodys = {
  'List { ParcelCard(item) }': ['ParcelCard'], 'store.remindAll()': ['.remindAll'], 'Button("好") {}.buttonStyle(PrimaryButtonStyle())': ['PrimaryButtonStyle'],
  'import Lottie\nLottieView(animation: .named("a")).playing()': [],
}

/** Stands for the names of iOS, so that no push waits for Apple: every word that the library, its examples and this file have. */
const invented = ['EmptySelection', 'cardStyle', 'ParcelCard', 'remindAll', 'PrimaryButtonStyle', 'tapp', 'widestRow', 'halfway', 'roomy']
const names = JSON.stringify([...new Set(['Sources', 'Catalog', 'packaging/template'].flatMap((one) => readdirSync(join(here, one), { recursive: true }).filter((file) => file.endsWith('.swift')).map((file) => join(here, one, file)))
  .concat(fileURLToPath(import.meta.url)).flatMap((file) => readFileSync(file, 'utf8').match(/\w+/g)))].filter((name) => !invented.includes(name)))

const ours = 'node_modules/@qijenchen/app-design-system'
/** The library in a product. */
function install(folder) {
  mkdirSync(join(folder, ours), { recursive: true })
  for (const part of ['Sources', 'packaging/template', 'packaging/skills', 'packaging/package.json']) symlinkSync(join(here, part), join(folder, ours, part.replace('packaging/', '')))
  mkdirSync(join(folder, 'build'), { recursive: true })
  writeFileSync(join(folder, 'build/apple-names.json'), names)
}
/** What `pack.mjs` puts in the template. */
const projectOfTemplate = 'relativePath = "../../node_modules/@qijenchen/app-design-system";\n'

/** The template with its app in `place`, as `init` and `add` write it. */
function makeProduct(folder, changes, place = app) {
  const inPlace = (text) => named(text, { name: 'starter', module: 'Starter', app: place })
  const write = (path, text) => {
    mkdirSync(dirname(join(folder, path)), { recursive: true })
    writeFileSync(join(folder, path), text)
  }
  const template = join(here, 'packaging/template')
  for (const entry of readdirSync(template, { recursive: true, withFileTypes: true }).filter((one) => one.isFile())) {
    const from = join(entry.parentPath, entry.name)
    write(inPlace(relative(template, from)), inPlace(readFileSync(from, 'utf8')))
  }
  write(`${place}/Starter.xcodeproj/project.pbxproj`, inPlace(projectOfTemplate))
  install(folder)
  // A design system that is another one is a copy, because everybody here uses the real one.
  if (Object.keys(changes).some((path) => path.startsWith(`${web}/`))) for (const part of ['package.json', 'src/tokens']) cpSync(join(here, web, part), join(folder, web, part), { recursive: true })
  else symlinkSync(join(here, web), join(folder, web))
  write(inPlace(settings), JSON.stringify({ ...JSON.parse(readFileSync(join(folder, inPlace(settings)), 'utf8')), version: JSON.parse(readFileSync(join(folder, ours, 'package.json'), 'utf8')).version }))
  writeFileSync(join(folder, 'package.json'), '{}')
  write('governance/lock.json', '{}')
  for (const [path, change] of Object.entries(changes)) {
    const before = [view, project, settings].includes(path) || path.endsWith('registration.flow.json') || path.startsWith(`${web}/`) ? readFileSync(join(folder, inPlace(path)), 'utf8') : ''
    const text = change(before)
    assert.notEqual(text, before, `沒有改到 ${path}：${change}`)
    write(inPlace(path), text)
  }
}
async function run(changes, index, place = app) {
  const folder = join(work, String(index))
  makeProduct(folder, changes, place)
  return promisify(execFile)(process.execPath, [check], { cwd: join(folder, place) }).then(({ stdout }) => ({ stdout, code: 0 }), ({ stdout, stderr, code }) => ({ stdout: stdout + stderr, code }))
}

// ── What nobody has done yet ─────────────────────────────────────────────────────────────

/** Every key of a flow, by its path. */
const keysOf = (part, path = []) => (part && typeof part === 'object' ? Object.entries(part).flatMap(([key, value]) => [[...path, key], ...keysOf(value, [...path, key])]) : [])
const without = (part, [key, ...rest]) => {
  if (rest.length > 0) return Object.assign(Array.isArray(part) ? [...part] : { ...part }, { [key]: without(part[key], rest) })
  return Array.isArray(part) ? part.filter((_, index) => index !== Number(key)) : Object.fromEntries(Object.entries(part).filter(([name]) => name !== key))
}

/** A right app without one of its parts, or with one of them called something else: every cell of the plan, every key of the flow, every name in Swift. */
function thoughtUp() {
  const flowFile = `${app}/Starter/WorkshopRegistration/workshop-registration.flow.json`
  const steps = JSON.parse(readFileSync(join(here, 'packaging/template', flowFile), 'utf8'))
  const code = readFileSync(join(here, 'packaging/template', view), 'utf8')
  const cells = goodPlan.split('\n').flatMap((line, row, lines) => (!line.startsWith('|') || /^\|-/.test(line) || /^\|-/.test(lines[row + 1] ?? '') ? [] : line.split(' | ').map((cell, at, all) => [
    `計畫少了「${cell.replace(/^\| | \|$/g, '').slice(0, 24)}」`,
    of(plan, () => lines.with(row, all.with(at, cell.replace(/[^|\s].*?(?=\s*\|?$)/, '')).join(' | ')).join('\n')),
  ])))
  const keys = keysOf(steps).map((path) => [`流程少了 ${path.join('.')}`, of(flowFile, () => JSON.stringify(without(steps, path)))])
  const words = [...bare(code).matchAll(/(?<=[(,]\s*)[a-z]\w*(?=:)|(?<=\w)\.[a-z]\w*|\.[a-z]\w*(?=\()|\b[A-Z]\w*(?=\()/g)]
    .map(({ index, 0: word }) => [`Swift 第 ${code.slice(0, index).split('\n').length} 行的 ${word} 寫成別的`, of(view, () => `${code.slice(0, index)}${word}Else${code.slice(index + word.length)}`)])
  return [...cells, ...keys, ...words]
}

/** What may stay unseen, and why. Anything else is a hole: a check for it, or a line here. */
const mayBeUnseen = [
  [/nodes\.\w+\.wide/, '寬螢幕的說明可寫可不寫'],
  [/^流程少了 nodes\.\w+\.trigger$/, '有的畫面自己出現，沒有東西可以按'],
  [/^Swift .*的 [a-z]/, 'iOS 和 app 自己的參數名稱，到 Mac 編譯時才知道'],
]
const problems = []
// Every name with which iOS changes how something looks: taught by a specification, or found when a product uses it.
const look = JSON.parse(readFileSync(new URL('./look.json', import.meta.url), 'utf8'))
for (const name of look) {
  const text = /^[a-z]/.test(name) ? `let a = b.${name}(c)` : `let a = ${name}(c)`
  if (lookNotTaught([{ file: 'a.swift', text }], { look, taught: new Set(), hasReason: () => false }).length !== 1) problems.push(`改外觀的「${name}」用了也沒有人看到`)
}
/** What is still to be written is said early, and is no fault before a release. */
const stillToWrite = [/半摺/, /打開直拿/, /摺著橫拿/, /plan\.md 說要用，程式裡沒有 workshop-registration\/registered：ToolbarItem/]
const cases = [...Object.entries(right).map(([name, changes]) => ({ name, changes })), ...Object.entries(said).map(([name, [changes, says]]) => ({ name, changes, says, isSaid: true })), ...Object.entries(broken).map(([name, [changes, says]]) => ({ name, changes, says }))]
cases.push(
  { name: '在網頁旁邊', changes: { [plan]: () => goodPlan }, place: beside },
  { name: '在網頁旁邊，自己的距離', changes: broken.自己的距離[0], says: /apps\/shop\/app\/Starter\/WorkshopRegistration\/WorkshopsView\.swift:\d+｜.*距離由 iOS/, place: beside },
)
const unseen = []
if (process.argv.includes('--invent')) for (const [name, changes] of thoughtUp()) cases.push({ name, changes: { [plan]: () => goodPlan, ...changes }, isInvented: true })
let next = 0
await Promise.all(Array.from({ length: cpus().length }, async () => {
  while (next < cases.length) {
    const index = next++
    const { name, changes, says, isInvented, isSaid, place } = cases[index]
    const { stdout, code } = await run(changes, index, place)
    if (isInvented) {
      if (code === 0) unseen.push(name)
      continue
    }
    if (name === '有計畫') for (const one of stillToWrite) if (!one.test(stdout)) problems.push(`「${name}」沒有說還缺什麼：${one}\n${stdout}`)
    if (name.startsWith('範例') && !/你的功能還沒開始/.test(stdout)) problems.push(`範例說自己沒有問題：\n${stdout}`)
    if (!says && (code !== 0 || /網頁改了|設計系統比較舊|沒有比對網頁/.test(stdout))) problems.push(`對的「${name}」被擋下，或說了不用說的：\n${stdout}`)
    if (says && (code !== (isSaid ? 0 : 1) || !says.test(stdout))) problems.push(`「${name}」沒有抓到（${code}）：\n${stdout}`)
    // Only what was broken, so that one rule does not hide behind another.
    const count = stdout.split('\n').filter((line) => line.startsWith('  ')).length
    if (says && count > 2) problems.push(`「${name}」一處報了 ${count} 行：\n${stdout}`)
  }
}))

// ── An app in a folder that is deeper than that of the template ─────────────────────────────────────────────────────────

const deep = join(work, 'deep')
makeProduct(deep, {}, beside)
for (const entry of readdirSync(join(deep, beside), { recursive: true, withFileTypes: true }).filter((one) => one.isFile())) {
  const file = join(entry.parentPath, entry.name)
  // Xcode starts where the project is, everything else where the file is.
  const from = file.endsWith('.pbxproj') ? join(deep, beside) : dirname(file)
  for (const [up] of readFileSync(file, 'utf8').matchAll(/(?:\.\.\/)+node_modules\/@qijenchen\/[\w-]+/g)) {
    if (!existsSync(join(from, up))) problems.push(`放在 ${beside} 時，${relative(deep, file)} 指不到 ${up}`)
  }
}

// ── What `add` writes into a product that is there ─────────────────────────────────────────────────────────────────────

const kit = join(work, 'kit')
cpSync(join(here, 'packaging'), kit, { recursive: true })
symlinkSync(join(here, 'scripts/ios'), join(kit, 'tools'))
writeFileSync(join(kit, 'security-pins.json'), '{ "overrides": { "leaf": "2.0.0" }, "lock": {} }')
mkdirSync(join(kit, 'template', app, 'Starter.xcodeproj'))
writeFileSync(join(kit, 'template', project), projectOfTemplate)
const { planApp, writeApp } = await import(pathToFileURL(join(kit, 'cli/app.mjs')))
const shop = join(work, 'web')
const webProduct = { 'package.json': JSON.stringify({ dependencies: { '@qijenchen/design-system': JSON.parse(readFileSync(join(here, web, 'package.json'), 'utf8')).version } }), 'governance/lock.json': '{}', 'apps/shop/package.json': '{}' }
function put(folder, files) {
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(folder, path)), { recursive: true })
    writeFileSync(join(folder, path), text)
  }
}
/** What is in the way in a product with these files, and what the plan pins. */
function planned(files, packages = {}) {
  rmSync(shop, { recursive: true, force: true })
  put(shop, { ...webProduct, 'package-lock.json': JSON.stringify({ packages }), ...files })
  return planApp(shop, 'shop-app', { '--in': beside })
}
const inTheWay = { 'plan.md': [], 'README.md': [`${beside}/README.md is there already`], 'ShopApp/ShopAppApp.swift': [`${beside}/ShopApp/ShopAppApp.swift is there already`] }
for (const [file, wanted] of Object.entries(inTheWay)) {
  const { problems: said } = planned({ [`${beside}/${file}`]: '' })
  if (said.length !== wanted.length || !wanted.every((one, index) => said[index].startsWith(one))) problems.push(`資料夾裡已經有 ${file} 時，add 說：${said.join('；') || '沒有問題'}`)
}
const pinned = [
  ['沒有裝', {}, 0], ['裝的比較舊', { 'node_modules/leaf': { version: '1.9.0' } }, 1], ['別人帶進來的比較舊', { 'node_modules/a/node_modules/leaf': { version: '1.9.0' } }, 1],
  ['裝的一樣新', { 'node_modules/leaf': { version: '2.0.0' } }, 0], ['包在別人的檔案裡', { 'node_modules/npm/node_modules/leaf': { version: '1.9.0', inBundle: true } }, 0], ['名稱很像的', { 'node_modules/@a/leaf': { version: '1.9.0' } }, 0],
]
for (const [name, packages, wanted] of pinned) {
  const { raised, changes: written } = planned({}, packages)
  if (raised.length !== wanted || /"leaf"/.test(written.find(({ path }) => path === 'package.json').text) !== wanted > 0) problems.push(`產品的 leaf ${name}時，add 寫了 ${raised.join('、') || '沒有'}`)
}
// ── Two apps in one repository ────────────────────────────────────────────────────────────────────────────────────────────

// Both still have the flow of the template, so everything that is kept by the name of a flow would be there twice.
const pair = join(work, 'pair')
const [loansApp, clubsApp] = [beside, 'apps/clubs']
put(pair, webProduct)
install(pair)
symlinkSync(join(here, web), join(pair, web))
const addTo = (name, given = {}) => {
  const plan = planApp(pair, name, given)
  if (plan.problems.length === 0) writeApp(pair, plan)
  return plan.problems
}
const command = (args, folder = '.', more = {}) => promisify(execFile)(process.execPath, [join(kit, 'cli/app-design-system.mjs'), ...args], { cwd: join(pair, folder), ...more })
  .then(({ stdout, stderr }) => ({ says: stdout + stderr, code: 0 }), ({ stdout, stderr, code }) => ({ says: stdout + stderr, code }))
async function twoApps() {
  const wrong = (what, { says, code }, isRight) => isRight || problems.push(`兩個 app，${what}（${code}）：\n${says}`)
  for (const [name, given] of [['loans', { '--in': loansApp }], ['clubs']]) {
    const said = addTo(name, given)
    if (said.length > 0) return problems.push(`兩個 app，加 ${name} 時 add 說：${said.join('；')}`)
  }
  const again = addTo('loans', { '--in': 'apps/shop/second' })
  if (!again.some((one) => one.includes(`also the name of ${loansApp}`))) problems.push(`兩個 app 同名，add 說：${again.join('；') || '沒有問題'}`)

  const sections = readFileSync(join(pair, 'governance/overlay.md'), 'utf8').match(/: end -->/g).length
  if (sections !== 1) problems.push(`兩個 app，規則寫了 ${sections} 次`)

  const fine = await command(['check'])
  wrong('都對', fine, fine.code === 0 && fine.says.match(/範例沒有問題/g)?.length === 2)
  const screen = join(pair, clubsApp, 'Clubs/WorkshopRegistration/WorkshopsView.swift')
  const text = readFileSync(screen, 'utf8')
  writeFileSync(screen, yellow[view](text))
  const faulty = await command(['check'])
  wrong('第二個有錯', faulty, faulty.code === 1 && faulty.says.includes(`${clubsApp}/Clubs/`) && !faulty.says.includes(`${loansApp}/Loans/`))
  for (const [args, folder] of [[['check', '--app', loansApp]], [['check'], 'apps/shop']]) {
    const alone = await command(args, folder)
    wrong(`只檢查沒有錯的：${args.join(' ')}`, alone, alone.code === 0 && alone.says.match(/範例沒有問題/g)?.length === 1 && !alone.says.includes('=='))
  }
  writeFileSync(screen, text)

  const which = await command(['record', '--only', 'workshop-registration', '--list'])
  wrong('說一條流程，沒說哪一個 app', which, which.code === 1 && [loansApp, clubsApp].every((one) => which.says.includes(`--app ${one}`)))

  const titles = (folder) => /title: '([^']+)'/.exec(readFileSync(join(pair, folder, '.storybook/flows/workshop-registration/index.story.tsx'), 'utf8'))?.[1]
  const stories = await command(['stories'])
  wrong('Storybook 的頁名', stories, stories.code === 0 && titles(loansApp).startsWith('Apps/loans/') && titles(clubsApp).startsWith('Apps/clubs/'))

  // One of them is recorded: the other one has the same flows, and is not.
  const wanted = JSON.parse(await listed('build/to-record.json'))
  put(pair, { [`${loansApp}/build/recordings/sources.json`]: JSON.stringify(Object.fromEntries(wanted.map(({ name, all: print }) => [name, { all: print }]))) })
  const left = await command(['record', '--changed', '--list'])
  wrong('一個錄過了', left, left.code === 0 && left.says.match(/^workshop-registration$/gm)?.length === 1 && left.says.match(/No flow has changed/g)?.length === 1)
}
/** A file of the first app in what goes to the Mac. Both are in there, and the library once. */
async function listed(path) {
  const { says, code } = await command(['handoff'])
  const file = join(pair, 'build/pair-for-mac.tgz')
  const inFile = code === 0 ? (await promisify(execFile)('tar', ['-tzf', file], { maxBuffer: 1e9 })).stdout.split('\n') : []
  const missing = [loansApp, clubsApp].flatMap((one) => ['app-design-system.json', path]
    .map((name) => `pair/${one}/${name}`)).concat('pair/record.sh', `pair/${ours}/package.json`).filter((one) => !inFile.includes(one))
  if (missing.length > 0) problems.push(`兩個 app，帶去 Mac 的檔案少了 ${missing.join('、')}：\n${says}`)
  return missing.length > 0 ? '[]' : (await promisify(execFile)('tar', ['-xzOf', file, `pair/${loansApp}/${path}`])).stdout
}
await twoApps()

// ── Recording on a Mac of GitHub ──────────────────────────────────────────────────────────────────────────────────────

/** `ios:record` without a Mac, with a folder that stands for GitHub and a `gh` that says what is in `says`. */
async function onGitHub() {
  const gitHub = join(work, 'github')
  const [repo, says, programs] = ['garden/recordings', join(gitHub, 'says'), join(gitHub, 'programs')]
  const remote = join(gitHub, `${repo}.git`)
  put(gitHub, { 'says/visibility': 'public', 'says/run': '{}', 'programs/gh': `#!/bin/bash
case "$*" in
  "api repos/${repo} "*) cat ${says}/visibility ;;
  "api repos/${repo}/actions/runs?"*) cat ${says}/run ;;
  "run download 7 --repo ${repo} --dir "*) cp -r ${says}/back "$7" ;;
  *) echo "gh $*" >&2; exit 1 ;;
esac` })
  chmodSync(join(programs, 'gh'), 0o755)
  const git = async (...args) => (await promisify(execFile)('git', ['-C', remote, ...args])).stdout.trim()
  await promisify(execFile)('git', ['init', '--quiet', '--bare', remote])
  const env = { ...process.env, PATH: `${programs}:${process.env.PATH}`, GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_COUNT: '1', GIT_CONFIG_KEY_0: `url.${gitHub}/.insteadOf`, GIT_CONFIG_VALUE_0: 'https://github.com/' }
  // A Mac would record here.
  const away = process.platform === 'darwin' ? ['handoff', '--send'] : ['record']
  const record = (...args) => command([...away, ...args], '.', { env })
  const run = (status, conclusion = null) => put(says, { run: JSON.stringify({ id: 7, status, conclusion, html_url: 'https://github.com/run/7' }) })
  const branches = async () => (await git('for-each-ref', '--format=%(refname:short)')).split('\n').filter(Boolean)
  const wrong = async (what, answer, code, pattern, there) => {
    const left = (await branches()).map((one) => one.replace(/^record-\w+$/, 'record')).join()
    if (answer.code !== code || !pattern.test(answer.says) || left !== there) problems.push(`在 GitHub 錄，${what}（${answer.code}，分支：${left}）：\n${answer.says}`)
  }
  const configure = (more) => [loansApp, clubsApp].forEach((one) => put(pair, { [`${one}/app-design-system.json`]: JSON.stringify({ ...JSON.parse(readFileSync(join(pair, one, 'app-design-system.json'), 'utf8')), ...more }) }))

  await wrong('沒有寫在哪裡錄，就只打包', await record('--all'), 0, /pair-for-mac\.tgz/, '')
  configure({ recordOn: repo })
  put(says, { visibility: 'private' })
  await wrong('私人的', await record('--all'), 1, /is private, and there every minute of a Mac costs money/, '')
  put(says, { visibility: 'public' })
  // Another folder with the name of what is built.
  put(pair, { [`${clubsApp}/Clubs/build/Steps.swift`]: '// 只有我們知道\n' })
  const asked = await record('--all')
  await wrong('沒有人答應', asked, 1, /^ {2}pair\/apps\/clubs\/Clubs\/WorkshopRegistration\/WorkshopsView\.swift$[^]*^ {2}pair\/apps\/clubs\/Clubs\/build\/Steps\.swift$[^]*^ {2}工作坊$[^]*^ {2}只有我們知道$[^]*nobody can answer here/m, '')
  if (/plan\.md|custom\.json|\.storybook|to-record\.json|pair\/node_modules/.test(asked.says)) problems.push(`在 GitHub 錄，不用給 Mac 的也會公開：\n${asked.says}`)
  const yes = ['--publish', /--publish (\w+)/.exec(asked.says)?.[1]]
  await wrong('答應的是別的內容', await record('--all', '--publish', '0'), 1, /nobody can answer here/, '')

  // Stopped while the Mac still records.
  run('in_progress')
  const first = spawn(process.execPath, [join(kit, 'cli/app-design-system.mjs'), ...away, '--all', ...yes], { cwd: pair, env, detached: true })
  const stopped = { says: '', code: 0 }
  for (const stream of [first.stdout, first.stderr]) stream.on('data', (more) => {
    stopped.says += more
    if (stopped.says.includes('in progress')) process.kill(-first.pid, 'SIGKILL')
  })
  await once(first, 'close')
  await wrong('送出去了', stopped, 0, /in progress: https/, 'main,record')
  const [, sent] = await branches()
  const workflow = await git('show', `${sent}:.github/workflows/record.yml`)
  const released = readFileSync(join(here, '.github/workflows/release.yml'), 'utf8')
  for (const [line] of workflow.matchAll(/^\s+(?:- uses|runs-on): .*$/gm)) if (!released.includes(line.trim())) problems.push(`在 GitHub 錄的設定檔有一行，發佈的彩排沒有用到：${line.trim()}`)
  if (!/^ {4}if: .*private/m.test(workflow) || !workflow.includes(`device: [${Object.keys(devices).join(', ')}]`)) problems.push(`設定檔沒有擋私人的，或少了裝置：\n${workflow}`)

  // The same command goes on with it, and takes in what has come.
  const recorded = async (isThere = () => true) => {
    for (const device of Object.keys(devices)) {
      const mac = join(gitHub, 'mac', device)
      for (const one of [loansApp, clubsApp]) {
        const flows = JSON.parse(readFileSync(join(pair, 'build/for-mac/pair', one, 'build/to-record.json'), 'utf8')).filter((flow) => flow.device === device)
        // Not one of the flows, because nothing here can be converted.
        put(join(mac, one, 'build'), { 'recordings/other/recording.json': '{}', 'recordings/sources.json': JSON.stringify(Object.fromEntries(flows.filter(isThere).map(({ name, all: print }) => [name, { all: print }]))), 'logs/said.txt': flows.every(isThere) ? 'Everything is recorded.\n' : 'error: A.swift\nNot everything worked.\n' })
      }
      put(says, { [`back/from-mac-${device}/pair-from-mac.tgz`]: '' })
      await promisify(execFile)('tar', ['-czf', join(says, `back/from-mac-${device}/pair-from-mac.tgz`), '-C', mac, ...[loansApp, clubsApp].flatMap((one) => [`${one}/build/recordings`, `${one}/build/logs`])])
    }
  }
  for (const one of ['sent.json', 'open.json']) rmSync(join(pair, 'build/on-github', one), { force: true })
  await recorded(({ device }) => device === 'iphone')
  run('completed', 'failure')
  await wrong('中斷了，在另一台電腦接上，時間到時只錄到一半', await record('--all'), 1, /sent already[^]*^Recorded 2 of 8\. The same command again records only the 6 that are left/m, 'main')
  await recorded()
  run('completed', 'success')
  await wrong('同一個指令只送剩下的', await record('--all'), 0, /^To record: workshop-registration-ipad, workshop-registration-duo, workshop-registration-duo-folded$[^]*Everything is recorded/m, 'main')
  await wrong('錄完就沒有要錄的', await record(), 0, /No flow has changed/, 'main')
  await wrong('全部重錄，同樣的內容不再問', await record('--all'), 0, /^(?![^]*(?:sent already|Publish it))[^]*^To record: workshop-registration, [^]*Everything is recorded/m, 'main')
  rmSync(join(says, 'back/from-mac-duo'), { recursive: true })
  await wrong('一台 Mac 沒有帶東西回來', await record('--all'), 1, /^Recorded 6 of 8/m, 'main')
  rmSync(join(says, 'back'), { recursive: true })
  await wrong('拿不回來的還留著', await record('--all'), 1, /The same command fetches it again/, 'main,record')
  await recorded(() => false)
  run('completed', 'failure')
  await wrong('紅的', await record('--all'), 1, /A\.swift[^]*^Recorded 0 of 2/m, 'main')

  // Somebody changed a word while the Mac recorded: nobody waits for that branch any more, and only that word is asked about.
  await git('branch', 'record-0', 'main')
  put(pair, { 'build/on-github/sent.json': JSON.stringify({ repo, branch: 'record-0' }) })
  const screen = join(pair, clubsApp, 'Clubs/WorkshopRegistration/WorkshopsView.swift')
  writeFileSync(screen, readFileSync(screen, 'utf8').replace('"工作坊"', '"活動"'))
  await wrong('改了一個字', await record('--all'), 1, /^Files: 1\n {2}\S+WorkshopsView\.swift\n\n[^]*^ {2}活動$[^]*nobody can answer here/m, 'main')
  put(says, { visibility: 'private' })
  configure({ recordingMayCost: true })
  await wrong('私人的，寫明了可以花錢', await record('--all'), 1, /nobody can answer here/, 'main')
  if (readFileSync(join(pair, 'build/for-mac/.github/workflows/record.yml'), 'utf8').includes('private')) problems.push('寫明了可以花錢，設定檔還是擋')
}
await onGitHub()

// What the README of the app says about its folders is so in the template.
const starter = join(here, 'packaging/template', app)
for (const [, path] of readFileSync(join(starter, 'README.md'), 'utf8').matchAll(/^\|.*?\|(.*)\|$/gm).flatMap(([, cell]) => [...cell.matchAll(/`([^`]+)`/g)])) {
  if (globSync(path, { cwd: starter }).length === 0) problems.push(`app 的 README 說有 ${path}，範本裡沒有`)
}
if (globSync('Starter/*.flow.json', { cwd: starter }).length > 0) problems.push('範本的流程沒有自己的資料夾')

// ── What a change makes out of date ───────────────────────────────────────────────────────────────────────────────────

const flow = (title, more = {}) => JSON.stringify({ title, product: '器材', start: 'list', nodes: { list: { title: '清單', detail: '清單。' } }, journeys: [], ...more })
const twoFlows = {
  [`${app}/Starter/Shared.swift`]: 'struct Name: View { var body: some View { Text("名稱") } }\n',
  [`${app}/Starter/Loans/loans.flow.json`]: flow('借器材', { devices: ['ipad'] }),
  [`${app}/Starter/Loans/LoansView.swift`]: 'struct LoansView: View { var body: some View { PersonRow() } }\n',
  [`${app}/Starter/People/people.flow.json`]: flow('找人'),
  [`${app}/Starter/People/PersonRow.swift`]: 'struct PersonRow: View { var body: some View { Name() } }\n',
  [`${app}/Starter/People/PeopleView.swift`]: 'struct PeopleView: View { var body: some View { PersonRow() } }\n',
  [`${app}/StarterUITests/LoansTests.swift`]: 'let recorder = try ScreenRecorder.flow("loans")\n',
  [`${app}/StarterUITests/PeopleTests.swift`]: 'let recorder = try ScreenRecorder.flow("people")\n',
}
const all = ['loans', 'loans-ipad', 'people', 'workshop-registration', 'workshop-registration-ipad', 'workshop-registration-duo', 'workshop-registration-duo-folded']
const loans = ['loans', 'loans-ipad']
/** The change of a file, and the recordings that it makes out of date. */
const changes = {
  '註解': [`${app}/Starter/Loans/LoansView.swift`, (text) => `// 說明\n${text}`, []],
  '一個流程的畫面': [`${app}/Starter/Loans/LoansView.swift`, (text) => text.replace('PersonRow()', 'PersonRow().disabled(true)'), loans],
  '一個流程的 flow.json': [`${app}/Starter/Loans/loans.flow.json`, (text) => text.replace('清單。', '全部。'), loans],
  '一個流程的測試': [`${app}/StarterUITests/LoansTests.swift`, (text) => `${text}try recorder.finish()\n`, loans],
  '別的流程也用的': [`${app}/Starter/People/PersonRow.swift`, (text) => text.replace('Name()', 'Name().bold()'), [...loans, 'people']],
  '別的流程沒有用的': [`${app}/Starter/People/PeopleView.swift`, (text) => text.replace('PersonRow()', 'PersonRow().bold()'), ['people']],
  '大家共用的': [`${app}/Starter/Shared.swift`, (text) => text.replace('名稱', '名字'), all],
  '強調色': [`${app}/Starter/Assets.xcassets/AccentColor.colorset/Contents.json`, (text) => `${text} `, all],
}
const several = join(work, 'several')
makeProduct(several, Object.fromEntries(Object.entries(twoFlows).map(([path, text]) => [path, () => text])))
const { outdated, sourcesOfFlows } = await (async () => {
  process.chdir(join(several, app))
  return import('./flow-sources.mjs')
})()
const before = Object.fromEntries(sourcesOfFlows().map(({ name, all: print }) => [name, { all: print }]))
for (const [name, [path, change, expected]] of Object.entries(changes)) {
  const text = readFileSync(join(several, path), 'utf8')
  writeFileSync(join(several, path), change(text))
  const found = outdated(sourcesOfFlows(), before).map((one) => one.name)
  if (found.toSorted().join() !== expected.toSorted().join()) problems.push(`改「${name}」要重錄 ${expected.join('、') || '0 個'}，算出 ${found.join('、') || '0 個'}`)
  writeFileSync(join(several, path), text)
}
process.chdir(here)

// ── Calls and names, without an app around them

// Only now, because it looks up which project it is in, and that was the one above.
const { isLookOfToday, unknownNames } = await import('./apple-names.mjs')
const library = join(here, 'Sources/AppDesignSystem')
for (const [text, says] of Object.entries(calls)) {
  const found = faultsInCalls([{ file: 'broken.swift', text }], library).map(({ fault }) => fault)
  if (found.length !== 1 || !says.test(found[0])) problems.push(`呼叫「${text}」：${found.join('；') || '沒有找到'}`)
}
// A library may say more than one in a line too. Ours does not, so this is another one.
const other = join(work, 'other')
mkdirSync(other)
writeFileSync(join(other, 'Gap.swift'), 'public enum Gap {\n  case inside, \n    around\n  public static let small: CGFloat = 1, large = 2\n}\n')
for (const [name, count] of [['large', 0], ['around', 0], ['huge', 1]]) assert.equal(faultsInCalls([{ file: 'a.swift', text: `let a = Gap.${name}` }], other).length, count, name)
for (const [text, wanted] of Object.entries(nobodys)) {
  const found = unknownNames([{ file: 'broken.swift', text: `import SwiftUI\n${text}` }], library, JSON.parse(names)).map(({ fault }) => /「(.+?)」/.exec(fault)[1])
  if (found.join() !== wanted.join()) problems.push(`名稱「${text}」：${found.join('；') || '沒有找到'}`)
}
// What a specification gives to products is right in a product.
const specifications = globSync('**/*.spec.md', { cwd: library }).map((file) => ({ file, text: readFileSync(join(library, file), 'utf8') }))
const allSpecifications = specifications.map(({ text }) => text)
for (const { file, text } of specifications) {
  const sources = codeForProducts(text).filter((code) => code.includes('(')).map((code) => ({ file, text: code }))
  const found = [...faultsInSwift(withoutTaught(sources, allSpecifications), () => false), ...linesNotForProducts(withoutTaught(sources, allSpecifications, { onlyThere: true }))]
  problems.push(...found.map(({ fault }) => `${file}｜產品照著寫會被擋：${fault}。元件裡面的寫法，放在「不是 iOS 給的」`))
}
if (process.argv.includes('--invent') && !await isLookOfToday()) problems.push('iOS 多了或少了改外觀的寫法：node scripts/ios/apple-names.mjs，再看規格要不要教')

rmSync(work, { recursive: true, force: true })
const reasonOf = (name) => mayBeUnseen.find(([which]) => which.test(name))?.[1]
for (const name of unseen.filter((one) => !reasonOf(one))) problems.push(`想出來的「${name}」沒有人看到`)
if (process.argv.includes('--invent')) console.log(`想出來的 ${cases.filter((one) => one.isInvented).length} 種，${mayBeUnseen.map(([which, why]) => `${unseen.filter((one) => which.test(one)).length} 種可以不管（${why}）`).join('，')}`)
if (problems.length > 0) {
  console.error(problems.join('\n'))
  process.exit(1)
}
const [fine, faulty] = [false, true].map((isBroken) => cases.filter(({ says, isInvented }) => !isInvented && Boolean(says) === isBroken).length)
const alone = Object.keys(calls).length + Object.values(nobodys).filter((wanted) => wanted.length > 0).length
console.log(`自我檢查：${fine} 種對的沒事，弄壞的 ${faulty + alone} 種都找到；改 ${Object.keys(changes).length} 種東西，要重錄的都算對；iOS 改外觀的 ${look.length} 個名稱都認得；沒有 Mac 時送去 GitHub 錄的每一步都對`)
