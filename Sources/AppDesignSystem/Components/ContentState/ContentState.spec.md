# ContentState

一份清單、一個畫面或一個區塊沒有內容時顯示的東西。層級：**原生加固定組法**：畫面用系統的 `ContentUnavailableView`、`ContentUnavailableView.search` 和 `ProgressView`，元件固定每種原因的圖示、「再試一次」按鈕、位置和旁白；一區裡是清單自己的列。不直接用原生，是因為每個會載入資料的畫面都要自己寫一次這些切換，最容易漏掉失敗和離線。

## 選哪一種

每一種都是「content cannot be displayed」的一個原因（[ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview)），並且「Provide clear next steps on any blank screens」（[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)）。

| 情況 | 寫法 | 動作 |
|---|---|---|
| 還沒好 | `.loading("正在載入器材")` | 沒有。改用灰色的列見 `Progress.spec.md` |
| 第一次使用，還沒有東西 | `.empty("沒有喜好項目", systemImage: …)` | 去加第一筆的按鈕；畫面上已經有加號就不放（`reminders-empty`） |
| 過濾後沒有 | `.empty("沒有符合的器材", …)` | 移除過濾條件 |
| 搜尋不到 | `.noSearchResults(文字)` | 沒有，字由 iOS 提供。給得出下一步的，例如到貨時通知我，改用 `.empty(…)` |
| 寬螢幕的右邊，沒有打開任何一筆。什麼時候會這樣，見 NavigationBar 規格的「寬螢幕」 | `NoSelection("未選取器材")`，見 NavigationBar 規格的「不是 iOS 給的」 | 沒有，也不加圖示和說明 |
| 沒有網路，而且沒有存過的資料 | `.offline` | 元件放「再試一次」 |
| 載入失敗 | `.failed("無法載入器材")` | 元件放「再試一次」 |
| 沒有權限 | `.noPermission("只有櫃台人員看得到")` | 「請求取用權」；app 送不出要求，就在說明裡寫找誰 |
| 被移除，或連結是錯的 | `.notFound("找不到這件器材")` | 回清單 |

## 何時不用

- 沒有網路，但有存過的資料 → 留著內容，標題下面一行說沒有連線、是什麼時候的資料：`.navigationSubtitle("離線 · \(saved.formatted(.relative(presentation: .named)))更新")`。[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)：「you could show cached or placeholder data and a nonintrusive label that describes the problem」。
- 內容還在，但有一件事失敗了 → 留著內容，用 `Notice`，[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)：「display it as close to the problem as possible」。
- 表單送出了 → 關掉面板，新的那一筆出現在畫面上，跟「行事曆」（`calendar-saved` 的畫面）和「聯絡人」（`contacts-new-saved` 的畫面）一樣，不另外給一頁「完成了」。一台裝置輪流用的，下一個人也看得到，所以回到空的第一頁。
- 剛做完一件事 → 不用說，[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)：「they only need to know when it doesn’t」。要能還原用 `Undo`。
- 下拉更新 → 用系統的 `.refreshable`，不要換成 `.loading`，[Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)：「A refresh control lets people immediately reload content」。

## 怎麼用

```swift
List(items) { … }
    .contentState(state) {
        Button("找器材") { … }
    } retry: {
        await load()
    }
    .refreshable { await load() }

Section("借用紀錄") {
    ContentStateRow(.failed("無法載入借用紀錄"), retry: load)
    ForEach(records) { … }
}
```

- `contentState` 直接接在清單後面，`.refreshable`、搜尋和上下的列都寫在它後面，沒有內容時才照樣能用。
- 沒有內容時，清單自己也要是空的：這個元件只疊在清單上面，不會把列藏起來。底色是 iOS 給空清單的。
- 沒有清單的畫面掛在 `Color.clear` 上。
- 標題的大小屬於那一頁，不屬於載入的狀態：還沒好、失敗、沒有權限、找不到，都跟有內容時用同一種，載入後內容才不會往上跳。`.navigationBarTitleDisplayMode(…)` 寫在切換狀態的外面。「捷徑」的「捷徑資料庫」沒有網路時和載入後，標題一樣大，也在同一個位置（模擬器的畫面：`offline-shortcuts-gallery`、`offline-shortcuts-gallery-loaded`）。
- 頁面其他內容都好、只有一區有問題 → 只有那一區放 `ContentStateRow`，其他照常顯示，[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)：「display it as close to the problem as possible」。`.ready` 時它不佔位置。
- 「再試一次」按下去會轉圈，`retry` 做完才停。要換成「正在載入」就在 `retry` 裡改狀態，位置不變。
- 沒有網路時，網路一回來就自己載入一次，跟按「再試一次」是同一件事：`.offline` 的整頁和一區，元件自己做；留著舊內容、寫著「離線」的頁面加 `.onNetworkReturn(isOffline:load:)`。
- 一區的下一步是一顆 `Button` 或 `Link`，不加樣式，清單把它排成自己的一列，跟[電池健康度](https://support.apple.com/zh-tw/101575)的下一步一樣。
- 給得出下一步就給按鈕，[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)：「guide people on actions they can take, and give them a button or link to do so if possible」。
- 按鈕不加樣式，樣子由 [ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview) 決定。
- 兩顆以上時，每一顆自己佔44高，一顆接著一顆，按得到的範圍才不會疊在一起；只有一顆時位置不變。[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)：「a button needs a hit region of at least 44x44 pt」；測試：testActionsDoNotOverlap。
- 標題說哪一件事，不寫「載入失敗」「錯誤」，也不寫錯誤代碼；說明寫原因或怎麼解決，不怪使用者。[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)：「avoid blame, and be clear about what someone can do to fix it」；[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)：「Avoid writing a title that doesn’t convey useful information」。

## iOS 給的

整頁是 iOS 的 [ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview) 和 `ProgressView`，樣子不設定，只有按鈕按得到的範圍是我們加大的，只有一顆時，字和字之間的距離不變；實測：contentstate-page-words、contentstate-page-action、contentstate-page-action-width、contentstate-page-action-colour、contentstate-page-top。轉圈馬上出現，不先等，[Loading](https://developer.apple.com/design/human-interface-guidelines/loading)：「Show something as soon as possible」。一區裡的見下表。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `first-use` | 還沒有東西，知道這裡會放什麼、從哪裡開始 | iOS 的 [`ContentUnavailableView`](https://developer.apple.com/documentation/swiftui/contentunavailableview)，「檔案」的空檔案夾（`files-empty`），「聯絡人」（`contacts-none-page`）和「捷徑」（`shortcuts-empty-page`）還沒有東西時 | `ContentUnavailableView`；整頁用兩種裡的哪一種 | — |
| `filtered` | 過濾到什麼都沒有，知道原因，回到全部 | 「照片」過濾後（`photos-filtered-list`，回到全部在 `photos-filtered` 的選單裡） | 「移除過濾條件」 | 「郵件」 |
| `failed`、`offline` | 這一頁沒載到，或沒有網路，再試一次 | 「捷徑」沒有網路時的「捷徑資料庫」（`offline-shortcuts-gallery`）、News 沒有網路的頁（`offline-news-tab-2-after`）、「地圖」沒有網路時搜尋（`offline-maps-search`）；[App Store 連不上時](https://support.apple.com/zh-tw/108093)，那個畫面沒有看過 | 失敗和離線的「再試一次」；每種原因的圖示和字；網路回來就自己載入 | [「訊息」的「尚未送達」](https://support.apple.com/zh-tw/118433)（再送一次自己寫的） |
| `not-found` | 打開別人傳來的連結，東西已經不在了，知道可能是什麼原因 | 「捷徑」打開已經不在的連結（`gone-link`）：「找不到捷徑」「捷徑連結可能無效或已遭刪除。」 | 標題說找不到，下面一句說兩個可能的原因。那裡沒有圖示，這裡有，因為每一種整頁的說明都由 `ContentState` 畫；那裡是從下面上來的一頁，拉下去就關掉；這裡是一整頁，所以有一顆按鈕回清單 | 「備忘錄」的[停止共享](https://support.apple.com/zh-tw/guide/iphone/iphe4d04f674/ios)：從別人的裝置上消失，什麼都沒說 |
| `kept` | 沒有網路，還是看上次存的，也知道那是什麼時候的 | News 沒有網路的時候（`offline-news-start-below-1`）：內容留著，標題下面灰色的那一行換成 Offline；什麼時候的，看[「郵件」的收件匣](https://support.apple.com/zh-tw/guide/ipad/ipad99a3ef9e/ipados)，那一行小字說多久以前更新的 | 說什麼時候更新的 | [「尋找」的裝置](https://support.apple.com/zh-tw/guide/iphone/iph09b087eda/ios)（離線時留著上次已知的位置，找不到時也會說） |
| `no-permission` | 這一頁不能看，知道要問誰，也能直接問 | [螢幕使用時間的「請求取用權」](https://support.apple.com/zh-tw/127512)、[問過以後的 App Store](https://support.apple.com/zh-tw/125399) | 沒有權限的整頁 | — |
| `section` | 一頁裡有一區沒有東西、還沒好 | 「健康」（`health-root`、`health-profile`） | 一區沒有東西；一區還沒好 | — |
| `section` | 一頁裡有一區沒載到，再試一次 | 「地圖」裡一個地點的照片，沒有網路的時候（`offline-maps-place-1-below-1`）：其他的都在，只有照片是灰的，沒有字；[「設定」的「軟體更新」](https://support.apple.com/zh-tw/108905)：說沒辦法檢查更新和原因，那個畫面沒有看過。排法看[電池健康度](https://support.apple.com/zh-tw/101575)，那裡沒有東西沒載到 | 一區沒載到 | News 清單的最後（`offline-news-start-end`；後面的沒來，是 `LoadMoreRow` 的事） |
| `section` | 一頁裡有一區沒有權限看 | [「尋找」裡看不到位置的朋友](https://support.apple.com/zh-tw/guide/iphone/ipha5f04100d/ios)：人在列表裡，位置看不到，下一步是「要求追蹤位置」；那個畫面沒有看過 | 一區沒有權限 | Safari 的「隱私權報告」（一份報告，不是壞掉）、Safari 的「下載項目」（一個檔案）、「訊息」的「尚未送達」（自己寫的沒送出去）、「設定」的「行事曆」（`values-settings-app-2`：看得到但不能改的開關是灰的，原因和連結在下面；這裡是看不到） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 一區沒有東西 | 一列灰色的字，整塊底色也是灰的（`Color(.tertiarySystemFill)`） | 沒有：`ContentUnavailableView` 是整個畫面用的 | 其他區還看得到 | 從 iOS 推導：「健康」的「未釘選主題」；實測：contentstate-empty-ground、contentstate-empty-height、contentstate-empty-size、contentstate-empty-colour、contentstate-empty-place；位置：跟「健康」一樣，在列的開頭，沒有圖示（`health-root`） |
| 一區還沒好 | 一列，只有轉圈，高度和灰的底色跟「健康」一樣；`.loading` 的字給旁白 | 沒有：同上 | 其他區還看得到 | 從 iOS 推導：「健康」的「分享」；實測：contentstate-loading-ground、contentstate-loading-height、contentstate-loading-middle、contentstate-loading-size；位置：跟「健康」一樣，在列的正中間，旁邊沒有字（`health-profile`）；左右差 4，「健康」的轉圈後面留了空的字 |
| 一區沒載到 | 一列字說哪一件事，沒有圖示；「再試一次」是下面自己的一列，整列都按得到 | 有：「地圖」和「設定」自己排的，沒有給 app 用的零件 | 其他區還看得到 | 從 iOS 推導：「地圖」的照片沒來，灰的格子還看得出是照片；一區的列沒來，只有字說得出少了什麼，所以照「軟體更新」寫一句，[「無法檢查更新項目。」](https://support.apple.com/zh-tw/108905)。排法照[電池健康度](https://support.apple.com/zh-tw/101575)的圖：一句話，下一步在下面一列；實測：contentstate-failed-height、contentstate-failed-text、contentstate-retry-height、contentstate-retry-place、contentstate-retry-colour；測試：testTryingAgain；位置：跟「電池健康度」一樣，字在列的開頭，下一步在下面一列（[電池健康度](https://support.apple.com/zh-tw/101575)） |
| 一區沒有權限 | 清單的 `Label`，前面一個鎖頭；有下一步就在下面自己一列。圖示跟字一樣是黑的，主色只給按得到的 | 有：「尋找」自己排的，沒有給 app 用的零件；清單的 `Label` 圖示是主色 `#0065ea` | 其他區還看得到 | 從 iOS 推導：跟「尋找」一樣，其他的都在，給得出下一步就放一顆按鈕；排法是清單的 `Label`，圖示的顏色照 News 說沒有網路的那一條，[Color](https://developer.apple.com/design/human-interface-guidelines/color)：「if you use your brand color to indicate that a borderless button is interactive, using the same or similar color to stylize noninteractive text is confusing」；實測：contentstate-row-text、contentstate-row-symbol-place、contentstate-row-symbol-size、contentstate-row-note、contentstate-row-symbol-colour；位置：跟 News 那一條一樣，圖示在字的前面（`offline-news-tab-2-after`） |
| 整頁用兩種裡的哪一種 | `ContentUnavailableView`：圖示 43.7×41.7，圖示到標題 26.7，說明一行高 24，說明到按鈕 32.2 | 有：「聯絡人」自己排的，圖示 48×48.3，圖示到標題 23，說明一行高 18.3，說明到按鈕 21.7 | iOS 自己就有兩種，給 app 用的是這一種；照「聯絡人」排，每個數字都變成我們寫的 | 從 iOS 推導：「捷徑」的「無自動化操作」也是這一種（`shortcuts-empty-page`）；畫面：`contacts-none-page`；位置：跟「聯絡人」一樣，在頁面的正中間（`contacts-none-page`） |
| 沒有權限的整頁 | 鎖頭，標題說誰才看得到，說明說找誰。app 送得出要求，就放「請求取用權」；按過以後按鈕不見，說明換成要求送給了誰 | 有：「螢幕使用時間」只給孩子的裝置用，沒有給 app 用的零件 | 知道要問誰，也知道問過了 | 從 iOS 推導：[網站上的「請求取用權」](https://support.apple.com/zh-tw/127512)，[問過以後的圖](https://support.apple.com/zh-tw/125399)上有鎖頭，還有一句話說要求送給了誰；測試：testAskingForAccess；模擬器量不到：擋住網站的那一頁打不開，「過濾」要先確認成年才能改，按了也不會變（`restricted-chosen`）；位置：跟「App Store」不一樣，那裡的頁面上還有別的內容，這裡整頁都沒有，由 `ContentUnavailableView` 放在正中間 |
| 每種原因的圖示和字 | 見「選哪一種」 | 有：搜尋不到的那一種，照用；沒有網路時，News 頁面最上面有一條，是劃掉的 Wi-Fi 和 No Internet Connection | 其他原因 iOS 沒有給 | 從 iOS 推導：符號都是 SF Symbols，沒有網路的那一個照 News（`offline-news-tab-2-after`），「沒有網際網路連線」是「地圖」沒有網路時的字（`offline-maps-search`）；測試：testWordsOfContentState；模擬器量不到：iOS 沒有固定哪一種原因用哪一個符號；位置：不放東西 |
| 失敗和離線的「再試一次」 | 元件自己放，一直看得到 | 有：「捷徑」沒有網路時，字的下面有「打開設定」；News 和「地圖」只有字，沒有按鈕。有網路以後，News 那一頁自己會載入（`offline-news-tab-2-on-again`），「地圖」的搜尋不會（`offline-maps-search-on-again`） | 沒有網路時照 News，網路一回來就自己載入；其他原因沒載到，手機不知道什麼時候會好，照「地圖」，等人再試。兩種都看得到下一步 | Apple 規範：[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「Provide clear next steps on any blank screens」；畫面：`offline-shortcuts-gallery`、`offline-news-tab-2-after`、`offline-maps-search`；「再試一次」這幾個字是[「訊息」沒送出時](https://support.apple.com/zh-tw/118433)的「再試一次」，那裡是人送的東西沒送到，是另一件事。那裡沒有：App Store 連不上的畫面沒有看過；測試：testWordsOfContentState；位置：跟「捷徑」一樣，在字的下面、正中間（`offline-shortcuts-gallery`），由 `ContentUnavailableView` 排 |
| 網路回來就自己載入 | 看得到「沒有網際網路連線」或「離線」的時候才聽，斷過又回來就載入一次，中間打開過別的頁面也算；網路一直都在，就是別的原因，等人按「再試一次」 | 有：News 沒有內容的那一頁自己會載入（`offline-news-tab-2-on-again`），沒有給 app 用的零件；留著舊內容的那一頁沒有看過 | 不用人盯著網路；網路回來了，也不會還寫著「離線」 | Apple 規範：[Networking Overview](https://developer.apple.com/library/archive/documentation/NetworkingInternetWeb/Conceptual/NetworkingOverview/WhyNetworkingIsHard/WhyNetworkingIsHard.html)「When the host becomes reachable again, your app should retry the connection attempt automatically without user intervention」，載入以前不先看有沒有網路：「You determine network connectivity by attempting to connect」；用 [`NWPathMonitor`](https://developer.apple.com/documentation/network/nwpathmonitor)；測試：testLoadsWhenNetworkIsBack、testLoadsAfterAnotherPage；位置：不放東西 |
| 說什麼時候更新的 | `.navigationSubtitle("離線 · \(saved.formatted(.relative(presentation: .named)))更新")` | 有：「郵件」的收件匣 | 知道看的是舊的 | 從 iOS 推導：[「郵件」](https://support.apple.com/zh-tw/guide/ipad/ipad99a3ef9e/ipados)的圖，「主要」後面隔一個點，寫多久以前更新，不寫幾點；沒有網路的字照[「尋找」](https://support.apple.com/zh-tw/104978)的「離線」：這一行不折行，寫得更長的話，最大字級就看不到時間；沒有網路就寫在標題下面灰色的那一行，跟 News 一樣（`offline-news-start-below-1`）；模擬器量不到：模擬器裡沒有「郵件」；位置：跟「郵件」一樣，在標題下面（[收件匣的圖](https://support.apple.com/zh-tw/guide/ipad/ipad99a3ef9e/ipados)），由 `navigationSubtitle` 排 |
| 「移除過濾條件」 | 過濾後沒有東西時，在頁面中間，跟 `ContentUnavailableView` 的圖示和字一起 | 有：「照片」放在過濾選單的最後，頁面上只寫沒有項目 | 不用再打開選單找 | Apple 規範：[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「Provide clear next steps on any blank screens」；測試：testTargetOfTextButton；位置：跟「照片」不一樣，Apple 說空的畫面上要看得到下一步 |
| 按下「再試一次」 | 轉圈，字換成「重試中⋯」，做完才停；旁白也說，又失敗就再說一次哪裡失敗 | 有：`UIButton` 自己會，SwiftUI 的按鈕沒有 | 知道按到了，還在等 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「Configure a button to display an activity indicator when you need to provide feedback about an action that doesn’t instantly complete」；測試：testTryingAgain |
| 旁白 | 狀態改變時讀出標題，標題沒變就讀出新的說明；畫面剛打開時照一般順序讀 | 沒有 | 看不到畫面換了 | Apple 規範：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Inform VoiceOver when visible content or layout changes occur」；模擬器量不到：測試聽不到旁白說的話 |

## 參考

- Apple：[ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview)、[Loading](https://developer.apple.com/design/human-interface-guidelines/loading)（盡快顯示東西，不要留白）
