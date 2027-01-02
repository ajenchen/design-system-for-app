# 做或改一個元件

規則在 `governance/overlay.md`。

## 步驟

1. 查 iOS 有沒有，再決定層級，寫在 `Sources/AppDesignSystem/Components/<名稱>/<名稱>.spec.md` 的開頭，也寫為什麼不是上一種：**原生**（iOS 有，直接用。也要有規格：何時用、怎麼用才跟整套一致）、**原生加固定組法**（例：`TextFieldRow`、`ItemRow`、`SelectionList`）、**自製**（iOS 真的沒有，例：`Tag`、`Avatar`）。
2. 需要程式的才寫 SwiftUI。內距外面加 `.spec(…)`，裡面加 `.specContent()`，Dev Mode 才看得到。畫的顏色和回報的顏色用同一個值。
3. 範例寫在 `Catalog/Catalog/Components/<名稱>/`：`<名稱>.examples.json` 寫有哪些範例，`<名稱>Examples.swift` 畫出來。`group` 要是 `Catalog.swift` 裡的一組。虛構的內容放 `Catalog/Catalog/App/SampleData.swift`，只有一個元件用的放它的範例檔。
   - 使用者不看也不會少懂什麼的，加 `"proof": true`：照樣錄和量，目錄、側欄和元件頁不列。
   - 說得出它證明哪一條規則、量測或測試，別處看不到，才多錄；沒有人再提到它，就拿掉。只差一列或一個值，加進現有的頁。
   - 流程和排法隨寬度改變的範例，加 `"devices": ["ipad", "duo", "duo-folded"]`；只是變寬，一個元件有一張就夠。
   - 只有測試會打開的頁加 `"only": "test"`：不拍，也不列。下表的由工具拍，不另開一頁。
   - iOS 另外畫的畫面（快速查看、分享面板）還在載入時是空的：用 `"waitFor"` 寫上面一定會有的標籤或識別碼，看到了才拍。
   - 回答一個常見的需求時，在 `apps/template/src/ios/pages/needs/needs.md` 加一列。
4. 沒有先便宜地跑過的，不進貴的那一步。錄影前：同一種寫法整個 repo 一起改，沒參與做的人先讀；新的或改過的測試用 `Record now` 單獨跑，連三次都綠才一起錄。檢查改了，先拿上次錄的畫面，把發佈最後的那幾步跑完。推送：`node scripts/ios/plan-recordings.mjs plan` 列出會重錄哪些。
5. 沒參與做的人看過才算完成：`packaging/skills/ios-app/SKILL.md` 的第 7 步，`node scripts/ios/reading.mjs --ask`。

| 拍什麼 | 在哪裡 | 哪些範例 |
|---|---|---|
| 平常、最大字級 | iPhone，和 `devices` 寫的 | 每一個 |
| 深色 | 只有 iPhone | 每一個 |
| 捲動、打字、搜尋、橫放、大一級的字、從右到左 | iPhone；iPad 拍橫放、窄視窗 | 一種排法一個 |

示範產品也一樣：畫面在 `Catalog/Catalog/Products/<產品>/`，步驟在旁邊的 `<流程>.flow.json`（怎麼寫見 `ios-app/SKILL.md` 的第 6 步），在 `Catalog/CatalogUITests/` 走一遍，畫面的名稱要一致。每一件事照 iOS 的哪裡做，寫在同一個資料夾的 `<產品>.spec.md`，用「在 iOS 哪裡做同一件事」那張表，第四欄直接寫從那裡拿了什麼。

## 每個元件都一樣的名稱

| 項目 | 約定 |
|---|---|
| app 寫的字 | 每個 init 兩種：`LocalizedStringResource`（直接寫的字，可以翻譯），和標 `@_disfavoredOverload` 的 `String`（資料）。同一個 init 的字一起換；值、人名、檔名、留言永遠是 `String` |
| 元件自己的字 | `word("再試一次")` 讀 `Resources/Common.xcstrings`，兩個以上的元件會說的放那裡；只有一個元件說的放 `<名稱>.xcstrings`，用 `word("…", in: "<名稱>")` 讀 |
| 第二行 | 名稱下面的叫 `subtitle`，一句話叫 `message`。`description` 只有兩種：`ContentState` 的說明，因為系統的 `ContentUnavailableView` 這樣叫；`Photo`、`GalleryPhoto` 給旁白讀的字 |
| 圖 | 跟字同一行、在前面的叫 `leading`，後面的東西叫 `trailing`，跟 `UICellAccessory` 一樣；自己站一塊的叫 `picture` |
| 動作 | 用動詞：`close:`、`add:`，不叫 `onClose:`。重試是 `retry: (@MainActor () async -> Void)?`，元件自己顯示正在做；只有往下載入更多用 `async throws` |
| 數量 | `limit` 是總共可以有幾個，`remaining` 是還可以加幾個，`maxShown` 是最多畫幾個 |
| 今天 | 讀 `@Environment(\.today)`，init 不收 `today`。只有預覽和測試會設定它 |
| 欄位 | 先名稱再 id：`FilterField.text("名稱", id: "name")`。人的參數叫 `people` |

## 依據怎麼寫

「不是 iOS 給的」每一列的最後一欄，先寫是哪一種依據，再寫怎麼驗證的，中間用「；」。iOS 本來就會做的不用寫；從它拿了哪個值，寫在「從 iOS 拿的」。

| 依據 | 什麼時候 |
|---|---|
| `Apple 規範：[頁名](網址)` | 規定的就是這一樣東西。引用那一句 |
| `從 iOS 推導：…` | 沒有寫明。寫是從哪個元件、數值或畫面來的 |
| `使用者：<六樣裡的哪一樣>` | 使用者說過可以不同的。不用再驗證 |
| `iOS 壞掉：iosfaults-…` | `iosfaults-*` 只用 iOS 程式證明，看得出差別的，我們的在 `iosfaults-*-ours`。使用者的原話和日期在 `IOSFaults.examples.json` 的 `decided` |

| 驗證 | 證明什麼 |
|---|---|
| `實測：<id>、<id>` | 距離、大小、位置、圓角、顏色、行數。寫在 `*.measures.json`，兩邊最多差兩個像素 |
| `測試：<測試的名稱>` | 點了會怎樣、旁白怎麼讀、離開時留下什麼。測試要在 iOS 自己的元件上做給人看 |
| `畫面：<畫面的名稱>` | 長什麼樣子、放在哪裡、寫什麼字。只能是模擬器裡 Apple 的 app，例如 `calendar-new` |
| `模擬器量不到：<為什麼>` | 模擬器沒有那個 app 或硬體 |
| `位置：<iOS 放在哪裡>` | 從 iOS 推導的，和「一列的排法」，沒有實測就一定要寫：`跟「訊息」一樣，<在哪裡>（<畫面或圖的連結>）`、`跟「訊息」不一樣，<為什麼>`，或 `不放東西` |

照 `scripts/ios/ios-version` 那一版 iOS，它是最新的。換版只改那個檔，一次全部重錄、重量，壞掉的地方再看一次。

只要說了放在哪裡（上面、旁邊、離多遠），依據又是 Apple 的 app 或只有 iOS 的錄影，就要有一項量從哪裡到哪裡的實測（`gap`、`inset`、`middle`）。距離是 iOS 的零件自己留的，在同一行寫「由 `Label` 排」。

## 在 iOS 哪裡做同一件事

有東西不是 iOS 給的元件，規格裡在「從 iOS 拿的」的上面放這張表。原生的只寫照 Apple 的 app 做的那幾樣：

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `uploading` | 看一個檔案傳了多少，不要了就停 | Safari 的「下載項目」（`system-screens-downloads`） | 正在傳的列；沒傳成的列 | 「訊息」、「檔案」 |

- 第二欄寫人要做的事，不寫長什麼樣子，一件事一列。
- 第三欄寫 app 和畫面，加上連結或錄影的名稱。找不到寫「沒有找到」，「也找過」至少寫三個真的看過的地方。
- 第四欄寫「從 iOS 拿的」和「不是 iOS 給的」裡那幾列的名稱，用「；」隔開；iOS 直接給的寫元件，例如 `Picker`。
- 那裡沒有、從別處拿的，在它那一列寫 `那裡沒有：<看了什麼>`。

## measures.json：量什麼

規格旁邊的 `<名稱>.measures.json`，一項量一種關係，兩邊的兩端都要是同一類東西：

```json
{ "measures": [
  { "id": "notice-title-message", "pair": "標題到說明", "what": "gap-y",
    "ios":  { "example": "tip-inline",   "from": "到期前收到提醒", "to": "器材到期的…" },
    "ours": { "example": "notice-kinds", "from": "3月15日休館",   "to": "當天到期的…" },
    "at": ["standard", "largest"] }
] }
```

- `example` 是錄影的資料夾，`screen` 是裡面的另一個畫面。`ios` 那邊只能有 iOS 自己畫的：原生元件，或模擬器裡 Apple 的 app。
- `at` 不寫是標準字級。裝置不用寫，兩邊都錄了就量；某一種不能量，寫 `"except": { "duo": "<為什麼>" }`。
- `what` 量兩端：`gap-x`、`gap-y`；`inset-left`、`inset-right`、`inset-top`、`inset-bottom`（從外面到裡面）；`middle-x`、`middle-y`；`share-top`（離上緣多遠，外面高度的百分之幾）。只量 `from`：`width`、`height`、`lines`、`corner`、`colour`（畫的東西）、`ground`（底）；底色是漸層時 `colour-top`、`colour-bottom`；外面那一圈 `colour-around`。
- 一端是畫面上的一個東西，要剛好找到一個：`借用中` 是整段文字，`器材到期的…` 是開頭；`Button(關閉)` 是種類加名稱；`Cell(投影機) > Image` 是那一格裡的圖；`Tag(可借用)` 是我們的元件，只能在 `ours`。
- iOS 沒有取名的東西看圖找：`ink: Button(關閉)` 是那裡畫的東西，`tint: …` 只算主色的，前面加 `first`、`last` 是一列的第一個、最後一個；`inside: …` 是圓或底色裡的東西，`white: …` 是漸層底色裡白色的東西；`around: Button(掃描)` 是它外面那一圈玻璃，後面要是空的頁面；`under: Popover` 是它正下面那一列。

## pairs.json：整張圖怎麼比

規格旁邊的 `<名稱>.pairs.json` 只寫哪一張跟哪一張比。圖上有什麼由程式列：

```json
{
  "pairs": [ {
    "state": "正在打字",
    "ours": { "example": "comment-typing", "in": ["Button(加入照片)", "CommentComposer(留言)"] },
    "ios":  { "example": "system-screens", "screen": "conversation-lines-1", "in": ["Button(加號)", "TextField(訊息)"] },
    "same": { "CommentComposer(留言)": "TextField(訊息)", "Button(加入照片)": "Button(加號)" },
    "because": { "「不是 iOS 給的」裡的那一列": ["CommentComposer(留言)｜寬"], "使用者：主色": ["Button(傳送)｜顏色"] }
  } ],
  "beside":  { "comment-typing/standard": { "上面的留言，在「一串留言」比過": ["Avatar(葉沐恩)", "Text(葉沐恩)"] } },
  "without": { "long": "iOS 沒有這種狀態：「訊息」「備忘錄」「郵件」" }
}
```

- `in` 是要比的地方，寫那裡面的零件；在清單裡就是那一整列。標題列寫 `["NavigationBar"]`。別的裝置寫它的錄影，例如 `"example": "itemrow-open-ipad"`。`npm run ios:pairs -- --parts <錄影>/<畫面>` 列出一張圖上全部的零件和它們的名稱，後面加 `NavigationBar` 就列標題列的。
- `same` 是我們的哪一個等於 iOS 的哪一個，名稱一樣的不用寫。我們沒有泡泡，字就等於 `["泡泡", "字"]`。畫面上寫的字跟零件的名稱不一樣，在 `ours` 或 `ios` 裡用 `words` 寫，例如 `{ "TextField(訊息) 的字": "iMessage" }`，因為英文字母和中文字不一樣高。名稱裡有錄影的時間，那一段寫「…」：`Button(聯絡人, …)`。
- 每一個零件比大小、圓角、離四邊最近的東西多遠、上下對在哪裡、顏色，文字比一行的高和行距。差超過兩個像素就列出來。不比的：頁面是白或灰、選單多高和開在哪裡、轉圈當下的灰、照片多大（頁面決定），和只因為字比較長而不同的另一邊；字太靠近邊還是會列出來。卡片裡的列從卡片的邊量起，沒有卡片的清單從螢幕的邊量起，iOS 自己差的 4 不算。
- 列出來的不改，就在 `because` 寫原因。原因只能是「不是 iOS 給的」裡的一列，而且那一列要寫出兩邊的數字；或 `使用者：<六樣裡的哪一樣>`。Apple 的圖有時是舊版的 iOS，或字比較大；那裡不一樣的大小、距離和顏色，可以寫 `實測：<同一個東西的量測>`，由錄影說現在的 iOS 是多少。
- 兩張圖上其他的東西，不是在別的狀態比過，就是在 `beside` 寫為什麼不用比。寫一張卡片的底，卡片上的東西就都算；寫 `[x, y, 寬, 高]`，那一塊裡的都算，例如清單右邊的索引。
- 每一個範例都要有一組，或在 `without` 寫原因，只有四種：`iOS 沒有這種狀態：<在哪裡找過>`；`整個畫面是 iOS 的：<哪一個>`；`跟「<比過的狀態>」一樣：<差在哪裡>`，別的元件的寫 `跟 ItemRow 的「lines」一樣：…`，程式會檢查多出來的零件；`找不到圖：<在哪裡找過>`，每次都會列出來，因為那裡沒有比過。
- 模擬器沒有的，`ios` 用 Apple 的圖，錄了圖但沒有零件的寫 `"picture": "system-screens/<畫面>.png"`：`--parts <圖的網址> <螢幕的寬是幾個像素> <x,y,寬,高>` 印出要抄的零件和 `sha`。圖不放進 git。玻璃的邊太淡，程式看不到，要放大看，自己補上；那一塊只有照片時，後面是什麼不是元件的事，`ground` 可以不寫；`--pictures` 再抓一次圖，說還缺什麼。

## 安裝好的技能怎麼用在 iOS

`.claude/skills/` 的技能是為網頁寫的，流程和判準照用，工具換成：

| 技能 | 在這裡怎麼做 |
|---|---|
| `ui-flow`、`delivery-handoff` | 照 `ios-app/SKILL.md` 的第 6 步；缺畫面就補測試，不補圖。它就是交接物 |
| `prototype` | 每個候選做法是同一個產品的另一個起點（`Catalog/Catalog/App/Products.swift` 裡的 `<產品>/<做法>`）和自己的一份 `.flow.json`，在 Storybook 並排比較 |
| `visual-audit`、`product-ui-audit` | 上面第 5 步 |
| `ux-audit` | 用 UI 測試實際操作；錄影時已經跑 Apple 的無障礙稽核，結果在每張圖旁邊的 `.json` |
| `code-quality-audit` | `npm run ios:typecheck` 不能有錯誤和警告 |

## 指令

檢查後面加元件的名稱只看那幾個，`-- --selftest` 證明它抓得到，`--recordings=<資料夾>` 換一份錄影。加減照 overlay.md「改東西」。

| 指令 | 回答什麼 |
|---|---|
| `npm run ios:basis` | 哪一條規則、哪個不是 iOS 給的東西、程式裡替 iOS 決定的哪一行沒有依據，哪個範例沒說 iOS 哪裡做同一件事。`-- --quotes` 拿引用 Apple 的每一句跟那一頁逐字比 |
| `npm run ios:measured` | iOS 的和我們的各是多少 |
| `npm run ios:pairs` | iOS 的圖上有、我們沒有或不一樣的是什麼 |
| `npm run ios:states` | 每個元件要看哪些狀態，哪些還沒有錄。只有 `longest`、`above-tabs`、`near-end` 要有範例 |
| `npm run ios:clean` | 什麼寫了兩次、指不到、沒有人用，和改過的規則 |
| `npm run ios:look` | 每一列有沒有照「一列的排法」，卡片和橫條的距離對不對，哪裡換了樣子。看得出來的由讀者看：`npm run ios:clean -- --ask` |
| `npm run ios:compare -- <改之前> <改之後>` | 兩次錄影差在哪裡 |
| `npm run storybook` | 看元件和流程。開著時改了定義檔，執行 `npm run ios:stories`；`npm run ios:check-storybook` 用瀏覽器檢查 |
| `npm run ios:typecheck`、`npm run ios:record` | 在 Mac 上編譯、錄影。`-- --only <名稱>` 只用 iPhone 錄這些，`-- --device ipad` 換裝置 |
| `npm run ios:recordings`、`npm run ios:convert` | 沒有 Mac 時拿 CI 最新的錄影（先 `gh auth login`），再轉成 Storybook 的格式 |
| `npm run ios:pack` | 打包 npm 套件。版號和發版見 `docs/ios-release.md` |

沒有 Mac 想先看畫面，在 commit 訊息寫 `Record now: tag-hues,List on ipad duo`：約 10 分鐘後，「iOS record now」的 `now` 有圖。不寫 `on` 只錄 iPhone。一行一台 Mac（`now`、`now-2`…），帳號最多 5 台。
