# Attachment

附上的檔案和照片，在表單、詳情頁和留言裡。層級：**自製**，看內容用系統的快速查看。iOS 有選檔案和看檔案的畫面，沒有給 app 用的「附件」列。附好的照「檔案」的清單（`files-columns-standard`），正在傳的和沒傳成的照 Safari 的「下載項目」（`system-screens-downloads`）。

## 怎麼用

- `AttachmentRow`：一個檔案，清單的一列。
- `AttachmentThumbnail`：一張照片或影片，照自己的比例（圖片加 `.aspectRatio(_:contentMode:)`；表單裡跟 [TestFlight](https://apps.apple.com/tw/app/id899247664) 一樣；在寫留言的輸入列裡見 Comment 規格）。同一則留言有好幾張時才是正方形。
- `AttachmentGrid`：好幾張照片並排，放不下就排到下一行。在清單和表單裡自己一個 `Section`，放在「加入照片」那一組的下面：照片直接放在頁面上，沒有卡片，跟 [TestFlight](https://apps.apple.com/tw/app/id899247664) 一樣。

```swift
@State private var preview: URL?

List {
    Section("講義") {
        ForEach(files) { file in
            AttachmentRow(
                file.name, size: file.size, date: file.date, status: file.status,
                open: { preview = file.url }, stop: { … }
            )
            .swipeActions { Button("移除", role: .destructive) { … } }
        }
        .onDelete { … }
    }
    Section("照片") {
        AddPhotosMenu("加入照片", remaining: 5 - photos.count) { … }
    }
    Section {
        AttachmentGrid {
            ForEach(photos) { photo in
                AttachmentThumbnail(photo.name, status: photo.status, remove: { … }) { photo.image }
            }
        }
    }
    .listSectionSpacing(.photos)   // TestFlight 的照片也靠近那一列
}
.quickLookPreview($preview, in: urls)
```

附好的照「檔案」（`files-columns-standard`），其他的照 Safari 的「下載項目」（`system-screens-downloads`）：

| 狀態 | 檔案列 | 照片 |
|---|---|---|
| `.ready` | 「上午9:32 - 2.4 MB」：日期和大小，只給一個就只有一個 | 照片本身 |
| `.uploading(nil)`，還在排隊 | 「等待中⋯」，後面的叉叉是取消 | 蓋一層霧面，中間轉圈 |
| `.uploading(0.45)` | 檔名下面是進度條和「1.2 MB/2.7 MB」，後面的叉叉是取消。沒給 `size` 就只有進度條 | 蓋一層霧面，中間是一圈進度 |
| `.failed(reason:progress:retry:)` | 進度條留在停下來的地方，變成灰色，下面是紅色的原因；後面是箭頭，點一下就繼續傳，不先問。沒給 `reason` 時寫傳了多少；再傳一次要從頭來的，不給 `progress`，就沒有進度條 | 蓋一層霧面，那一圈留在停下來的地方，變成灰色，中間是同一個箭頭，點照片就繼續傳；原因是照片下面的紅字。沒給 `progress` 就只有箭頭 |
| `.failed(reason:)`，再試也沒用 | 只有紅色的原因 | 照片本身，下面是紅色的原因 |

## 規則

| 規則 | 依據 |
|---|---|
| 傳完就是 `.ready`，不另外寫「已上傳」 | [Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「because people typically expect their action or task to succeed, they only need to know when it doesn’t」 |
| 失敗要寫原因，不只變紅 | [Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「Show people when a command can’t be carried out and help them understand why.」；[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)「Convey information with more than color alone.」 |
| 原因要寫人可以怎麼辦：「超過50 MB，請換小一點的檔案」。這時再試一次也沒用，所以不給 `retry` | [Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「When an error message is necessary, display it as close to the problem as possible, avoid blame, and be clear about what someone can do to fix it.」 |
| 上傳時可以取消 | [Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)「If people can interrupt a process without causing negative side effects, include a Cancel button.」 |
| 移除一張照片：照片角落的叉叉 | 表單裡是[TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664)，留言裡是「訊息」輸入欄裡的照片（`conversation-photo`） |
| 移除已經存檔的：還原得了就直接移除，見 `Undo.spec.md`；還原不了才先問 | [Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)「In comparison, when people take an uncommon destructive action that they can’t undo, it’s important to display an alert in case they initiated the action accidentally.」；用哪一種見 Alert 規格的「選哪一種」（`contacts-delete`） |
| 照片滿了，「加入照片」停用，組的下面寫最多幾張 | iOS 的圖庫滿了也是停用；測試：testPhotoPickerStopsAtTheLimit |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `files` | 看這件東西附了哪些檔案，找到要的那一個 | [「行事曆」行程的附件](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios)，手冊沒有圖，一列的樣子照「檔案」的清單 | 移除一個檔案；檔名、第二行的字；圖示到檔名、檔名到第二行；種類的圖示；縮圖；檔案列的排法 | 「檔案」的清單（在自己全部的檔案裡找一個） |
| `uploading` | 看一個檔案傳了多少，不要了就停，停了就再傳 | Safari 的「下載項目」（`system-screens-downloads`） | 正在傳的列；沒傳成的列；停下來的進度條的顏色；沒有進度條的列（等待中、再試也沒用），檔名到第二行、第二行的字；沒傳成的原因 | 「訊息」、「檔案」 |
| `photos` | 填一張回報或表單時，加幾張照片，拿掉加錯的 | [TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664) | 頁面上的照片；頁面上照片的叉叉；加入照片的那一列放哪裡；好幾張照片怎麼排；很寬的照片 | 「聯絡人」、行事曆 |
| `uploading` | 看照片傳了多少 | [「照片」上傳到 iCloud](https://support.apple.com/zh-tw/guide/iphone/iph961b96c4d/ios) | 照片上的上傳進度 | Safari 載入一頁時的圓圈 |
| `uploading` | 照片沒傳成，再傳一次 | [「照片」的「無法上傳」相簿](https://support.apple.com/zh-tw/101984) | 照片上的再試一次 | 「訊息」、「郵件」、「檔案」、備忘錄、TestFlight |
| `photos`、`preview` | 看附了什麼：點一張照片或一個檔案，放大看 | iOS 的 [`quickLookPreview`](https://developer.apple.com/documentation/swiftui/view/quicklookpreview(_:in:)) | 點開來看 | — |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 正在傳的列 | Safari 的「下載項目」（`system-screens-downloads`）：檔名、進度條、「傳了多少/全部」由上往下，後面是取消；[`ProgressView`](https://developer.apple.com/documentation/swiftui/progressview) 的 `label` 和 `currentValueLabel`；實測：transfer-row-height、transfer-name-start、transfer-bar-place、transfer-amount-gap、transfer-amount-height、transfer-amount-colour、transfer-bar-end、transfer-cancel-width | 高78。檔名、進度條和下面那一行由系統自己排：檔名的中間到進度條的中間16，檔名到下面那一行12；下面那一行是灰色的 `caption`，高14。進度條離叉叉26。叉叉是主色的 `xmark`，`subheadline` 加 `imageScale(.large)`，寬15，沒有底色 |
| 沒傳成的列 | Safari 的「下載項目」（`system-screens-downloads`）：停下來的，進度條和傳了多少都留著，進度條變成灰色，後面換成箭頭，點一下就繼續；實測：transfer-again-width、transfer-again-height；測試：testOneTapSendsAgain | 進度條的顏色見「不是 iOS 給的」；主色的 `arrow.clockwise`，跟叉叉同一個大小，17×20 |
| 移除一個檔案 | 「行事曆」行程的附件（[加入附件](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios)）：「若要移除附件，請點一下行程，點一下「編輯」，向左滑過附件，然後點一下「移除」。」；編輯時的紅色減號來自 [`onDelete(perform:)`](https://developer.apple.com/documentation/swiftui/dynamicviewcontent/ondelete(perform:)) 和 [`EditButton`](https://developer.apple.com/documentation/swiftui/editbutton)；測試：testFileIsTakenAwayWithTheWordOfCalendar | 左滑，按「移除」。也可以先按標題列的「編輯」。`onDelete` 自己的按鈕寫「刪除」，所以加 [`swipeActions`](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:)) |
| 檔名、第二行的字 | 「檔案」的清單（`files-columns-standard`）；那裡沒有：見「檔案列的排法」；實測：file-name-height、file-note-height、file-note-colour | `body`，高20；灰色的 `footnote`（`secondaryLabel`），高16；「日期 - 大小」：今天的是時間，前一天是「昨天」，更早是「2018/9/10」；檔名太長用「…」截掉，點開看得到全名。清單加了 `.rows(.fromTop)` 就不截，往下折 |
| 圖示到檔名、檔名到第二行 | 「檔案」的清單；那裡沒有：見「檔案列的排法」；實測：file-name-start、file-note-gap | 12、2.67 |
| 沒有進度條的列（等待中、再試也沒用），檔名到第二行、第二行的字 | Safari 的「下載項目」（`system-screens-downloads`）；實測：transfer-note-gap | 4、`caption` |
| 種類的圖示 | [`icons`](https://developer.apple.com/documentation/uikit/uidocumentinteractioncontroller/icons)，由副檔名決定；格子照「檔案」的清單，紙的大小照 Safari 的「下載項目」；那裡沒有：見「檔案列的排法」；實測：file-column、file-name-start、transfer-paper-width、transfer-paper-height | 格子48×48，離檔名12。iOS 給的圖示是51，邊上是空的，不縮小就放進去，紙寬34、高45。紙在格子的正中間，所以檔名每一列還是從同一條線開始。字級最大時，「檔案」的是141（`files-columns-largest`），我們的是135：iOS 給 app 的只有 `ScaledMetric` |
| 縮圖 | 「檔案」的清單（[App Store 的圖](https://apps.apple.com/tw/app/id1232058109)「Organize folders」，那張圖1點是2.154點陣：橫的寬48、離檔名12，直的寬36、高48，在中間）；那裡沒有：見「檔案列的排法」；模擬器量不到：模擬器的「檔案」裡只有檔案夾 | 跟圖示放在同一個48×48裡，照自己的比例，不裁成正方形；圓角3 |
| 頁面上的照片 | [TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664)（App Store 的第三張圖，1點是2.49點陣：一列高52，跟 iOS 的一樣）；模擬器量不到：模擬器裡沒有 TestFlight | 直接放在頁面上，沒有卡片，跟卡片從同一條線開始；那一組用 `.listSectionSpacing(15)`，從那一列到照片是30，跟 TestFlight 一樣；寬100，高照自己的比例，圓角16 |
| 頁面上照片的叉叉 | [TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664)（同一張圖）；模擬器量不到：模擬器裡沒有 TestFlight；測試：testPhotoHasRoomForTwoButtons | 白色的叉，`systemGray` 的圓18，外面一圈 `systemBackground` 2；中心離照片的上緣5.8、右緣2.6，一半在照片外面。圖上只有淺色，那一圈是白色；兩個都是系統的顏色，深色由系統換，那一圈是黑色 |
| 加入照片的那一列放哪裡 | [TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664)：「Attach Screenshots」自己一張卡片，照片在它下面 | 「加入照片」自己一個 `Section`，下一個 `Section` 是照片 |
| 照片並排（留言裡） | [`GridItem(.adaptive)`](https://developer.apple.com/documentation/swiftui/griditem/size-swift.enum/adaptive(minimum:maximum:))「prefers to insert as many items of the minimum size as possible」 | 間距是系統的預設 |
| 點開來看 | [`quickLookPreview`](https://developer.apple.com/documentation/swiftui/view/quicklookpreview(_:in:)) | 縮放、分享、上一個、下一個 |
| 用詞 | iOS 自己的字；測試：testWordsOfAttachment | 「等待中⋯」「無法上傳」；「取消上傳⋯」照「取消下載」 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 檔案列的排法 | 圖示、檔名，第二行是日期和大小，或是狀態，後面是叉叉或箭頭。見 Layout 規格的「一列的排法」 | 沒有 | 跟旁邊的列同一種排法 | 從 iOS 推導：「檔案」的清單，圖示、檔名，下面是日期和大小；那裡沒有：附件在「行事曆」裡的樣子看不到，模擬器的「行事曆」不收我們下載的檔案（`calendar-attachment-folder`），使用手冊也只有字，所以照「檔案」：一樣是一列一個檔案，人用圖示、檔名、日期和大小認出要的那一個；怎麼對齊見 Layout 規格；上下的空白由 `List` 留，所以列高78，跟「下載項目」一樣，比「檔案」的64高；實測：file-name-start、file-note-gap、transfer-row-height；位置：跟「檔案」的清單一樣，圖示在前面，檔名在上、大小在下（`files-columns-standard`）；按鈕跟 Safari 的「下載項目」一樣在最後面。那裡最後還有一個放大鏡，帶人去看檔案存在哪裡；附件就在這一頁，所以沒有，進度條寬226，比那裡的219長 |
| 停下來的進度條的顏色 | `systemGray`，`#8E8E93` | 有：Safari 的是 `#989898`，沒有名字 | 自己寫一個數字，深色模式和「增加對比」就不會跟著變 | 從 iOS 推導：Safari 的「下載項目」停下來時變成灰色（`downloads-stopped`）；[Color](https://developer.apple.com/design/human-interface-guidelines/color)「Avoid hard-coding system color values in your app.」；位置：跟「下載項目」一樣，還是同一條進度條（`downloads-stopped`） |
| 沒傳成的原因 | 檔案寫在「傳了多少」的那一行，沒有進度條時就在檔名下面；照片寫在照片下面、對中間；都是 `caption`，顏色是 `ColorToken.errorText` | 沒有：Safari 停下來的只寫傳了多少，不寫為什麼 | 看不到原因，就不知道再試一次有沒有用 | Apple 規範：[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「When an error message is necessary, display it as close to the problem as possible」；使用者：狀態色；實測：transfer-amount-gap、transfer-note-gap、photo-reason-height、photo-reason-middle；位置：跟 Safari 的「下載項目」的「傳了多少」一樣，在進度條下面（`downloads-stopped`）；照片的跟「檔案」的圖像檢視一樣，在圖的下面、對中間（`files-folders`） |
| 照片上的再試一次 | 跟上傳進度同一層霧面，中間是檔案列的那個箭頭，整張照片都能點 | 沒有：「照片」把沒傳成的放進「無法上傳」相簿，沒有再試一次的按鈕，要先存到「檔案」再重新輸入 | 再傳一次不該要離開這一頁 | 從 iOS 推導：Safari 的「下載項目」停下來時的箭頭；那裡沒有：[「無法上傳」相簿](https://support.apple.com/zh-tw/101984)的步驟裡沒有按鈕；測試：testOneTapSendsAgain；位置：跟「下載項目」不一樣，那裡箭頭在列的最後面，照片的旁邊是下一張照片，所以在進度圈原來的地方 |
| 照片上的上傳進度 | 蓋一層系統的霧面，中間是系統的一圈：[`Gauge`](https://developer.apple.com/documentation/swiftui/gaugestyle/accessorycircularcapacity) 的 `.accessoryCircularCapacity`，主色，寬58（`progress-round-ios`），裡面不寫數字；停下來就變成 `systemGray`；還不知道傳多少時是系統的轉圈 | 有：「照片」上傳到 iCloud 時，帳號圖像周圍的那一圈，沒有給 app 用 | 照片是一個東西，不是一列，放不下橫的進度條；直接畫在照片上會看不清楚 | 從 iOS 推導：「[照片](https://support.apple.com/zh-tw/guide/iphone/iph961b96c4d/ios)」「部分填滿的藍色圓圈：正在上傳照片到 iCloud」「部分填滿的灰色圓圈：已暫停上傳」；圓的 `ProgressView` 只會轉，不會填滿（`progress-round-ios`）；[Materials](https://developer.apple.com/design/human-interface-guidelines/materials)「Thinner materials, which are more translucent, can help people retain their context by providing a visible reminder of the content that’s in the background.」；模擬器量不到：模擬器沒有登入 iCloud，「照片」不會上傳；位置：跟「照片」不一樣，那裡一圈是所有照片一起的，圍著帳號圖像；我們每一張各有自己的，所以在那一張照片的正中間 |
| 好幾張照片怎麼排 | 一張接一張，相隔20，放不下就到下一行，上緣對齊 | 沒有：圖上只有一張照片 | 叉叉按得到的範圍伸出照片右邊19.4，不能蓋到下一張 | 從 iOS 推導：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「a button needs a hit region of at least 44x44 pt」；那裡沒有：「Send Feedback」的圖上只有一張照片；測試：testPhotoHasRoomForTwoButtons；位置：跟 TestFlight 的「Send Feedback」一樣，從卡片的左緣開始（[第三張圖](https://apps.apple.com/tw/app/id899247664)） |
| 很寬的照片 | 寬一樣是100，4比3的高75；最低58，超過的左右裁掉 | 沒有：圖上只有一張直的照片，高218.2 | 都一樣寬，才排得整齊；再低就放不下上傳進度的那一圈 | 從 iOS 推導：系統的一圈寬58（`progress-round-ios`）；那裡沒有：「Send Feedback」附的是螢幕截圖，都是直的；位置：不放東西 |
| 留言裡照片最小的寬度 | 88 | 沒有：`.adaptive` 一定要給一個數字 | 照片和叉叉是兩個按鈕，各要44 | 從 iOS 推導：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「As a general rule, a button needs a hit region of at least 44x44 pt — in visionOS, 60x60 pt — to ensure that people can select it easily, whether they use a fingertip, a pointer, their eyes, or a remote.」；測試：testPhotoHasRoomForTwoButtons；位置：不放東西 |
| 上傳失敗 | 旁白主動說一次 | 沒有 | 畫面變了，看不到的人也要知道 | Apple 規範：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Inform VoiceOver when visible content or layout changes occur」；模擬器量不到：測試聽不到旁白說的話 |

## 無障礙

- 叉叉讀「移除量尺和鉛筆」，上傳中讀「取消上傳⋯」；箭頭讀「老師的提醒.m4a，再試一次」，原因跟名稱一起讀（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Provide alternative labels for all key interface elements.」）。
- 照片的 `name` 寫拍了什麼，沒有才用檔名（同一頁「Describe meaningful images.」）。
