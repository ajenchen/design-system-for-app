# PhotosPicker

加入照片：`AddPhotosMenu`。層級：**原生加固定組法**。選照片、相機、選檔案都是系統的畫面。

選單照[「備忘錄」](https://support.apple.com/zh-tw/118442)加附件的選單：附加檔案、分隔線、選擇照片、拍照，同樣的字、圖示和順序。它另外有錄音、影像樂園和掃描，跟加入照片無關，所以沒有；只收照片，所以不寫「或影片」。SwiftUI 沒有把這三個放在一起的元件。

分工：`AddPhotosMenu` 管照片怎麼進來，`Attachment` 管附上的照片長什麼樣子。

## 什麼時候不用

- 只從圖庫選，不需要相機 → 直接用系統的 [`PhotosPicker`](https://developer.apple.com/documentation/photosui/photospicker)。
- 選文件 → 系統的 [`.fileImporter`](https://developer.apple.com/documentation/swiftui/view/fileimporter(ispresented:allowedcontenttypes:allowsmultipleselection:oncompletion:))。

## 怎麼用

```swift
Section {
    AddPhotosMenu("加入照片", remaining: 5 - photos.count) { files in
        for file in files { upload(file) }
    }
} footer: {
    if photos.count == 5 { Text("選取最多5張照片。") }
}
Section {
    AttachmentGrid { ForEach(photos) { … } }
}
.listSectionSpacing(.photos)

CommentComposer(text: $draft) { send() } buttons: { AddPhotosMenu("加入照片") { … } }   // 留言列：只剩圖示
AddPhotosMenu("加入照片") { … }.fixedSize()               // 不在清單裡，不然會佔滿寬度
```

選好就馬上拿到 `PickedFile`，內容可能還在 iCloud。先把它放上畫面，狀態是 `.uploading(nil)`，再讀內容：

```swift
let url = try await file.file()      // 複製到 app 的暫存資料夾
```

剛拍的照片存成 HEIC，用 iOS 自己的壓縮。圖庫裡的照片要不要轉檔由 iOS 決定（[預設](https://developer.apple.com/documentation/swiftui/view/photospicker(ispresented:selection:maxselectioncount:selectionbehavior:matching:preferreditemencoding:))「Setting it to .automatic means the best encoding determined by the system will be used.」），所以格式看 `file()` 給的檔案的副檔名，伺服器 HEIC 和 JPEG 都要收。照片還沒讀到時，`name` 只有「照片」，沒有副檔名。

## 規則

| 項目 | 規則 |
|---|---|
| 名稱 | 「加入照片」，[動詞開頭](https://developer.apple.com/design/human-interface-guidelines/buttons)。留言列只有圖示，旁白讀同一個名稱 |
| 位置 | 清單裡自己一個 `Section`，照片在下一個。留言時在輸入欄前面；實測：photospicker-to-field |
| 上限 | `remaining` 是還可以加幾張，到了就停用。平常不用寫：選照片時 iOS 自己會寫「選取最多5張照片。」。滿了才在下面[寫為什麼](https://developer.apple.com/design/human-interface-guidelines/feedback) |

## 權限

- 照片圖庫[不用問](https://developer.apple.com/documentation/photokit/selecting-photos-and-videos-in-ios)：系統的選擇畫面只把選到的交給 app。
- 相機要在 Info.plist 寫 [`NSCameraUsageDescription`](https://developer.apple.com/documentation/bundleresources/information-property-list/nscamerausagedescription)，選單才有「拍照」。[按了才問](https://developer.apple.com/design/human-interface-guidelines/privacy)。
- 拒絕過相機 → 說明原因，加「前往『設定』」（[`openSettingsURLString`](https://developer.apple.com/documentation/uikit/uiapplication/opensettingsurlstring)）。

不用錄「最長的字」：標題是 app 自己寫的動作，不是人輸入的，只寫幾個字（[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「To use text, write a few words that succinctly describe what the button does.」）。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `menu` | 加照片：從圖庫、相機或檔案 | [備忘錄加附件的選單](https://support.apple.com/zh-tw/118442) | 三個來源放在一起 | 提醒事項 |
| `form` | 填一張回報時附上照片 | [TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664) | 清單裡的樣子 | 「行事曆」新行程的「加入附件⋯」（給行程附檔案）、「聯絡人」的「加入照片」（代表那個人的一張）、提醒事項 |
| `message` | 寫留言時加照片 | 「訊息」輸入欄前面的加號（`conversation-rest`） | 留言時的樣子 | — |
| `limit` | 知道最多能加幾張、哪幾個沒加進去 | iOS 選照片的畫面，`photosPicker`（`peoplepicker-ios-photos`） | 滿了的時候；檔案選太多 | 備忘錄、提醒事項、「日誌」、「照片」的共享相簿 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 三個來源放在一起 | 一個按鈕加選單。往上打開時，檔案也在最上面 | 沒有。圖庫、相機、檔案是三個分開的東西 | 照片可能在這三個地方 | 從 iOS 推導：[「備忘錄」](https://support.apple.com/zh-tw/118442)加附件的選單；測試：testMenuHasTheOrderOfNotes；位置：跟「備忘錄」一樣，由 `Menu` 排，檔案在最上面，分隔線下面是照片和相機 |
| 清單裡的樣子 | 只有字，沒有圖示 | 有：清單裡的選單，`Label` 的圖示和字都會出現 | 表單裡的按鈕，字已經說清楚 | 從 iOS 推導：TestFlight「Send Feedback」裡的「Attach Screenshots」，只有主色的字（[第三張圖](https://apps.apple.com/tw/app/id899247664)）；模擬器量不到：模擬器裡沒有 TestFlight；實測：photospicker-words-left；位置：跟 TestFlight 一樣，在照片上面，自己一張卡片（[第三張圖](https://apps.apple.com/tw/app/id899247664)） |
| 留言時的樣子 | 只有加號 | 有：選單的按鈕，`Label` 有圖示也有字 | 寬度留給輸入欄 | 從 iOS 推導：「訊息」輸入欄前面的加號（`conversation-rest`）；實測：photospicker-to-field；位置：跟「訊息」一樣，在輸入欄前面（`conversation-rest`） |
| 清單裡能按的範圍 | 整列的寬，高44 | 有：選單只有字的地方能按 | 只有一行字高，不到 44 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「a button needs a hit region of at least 44x44 pt」；測試：testMenuOpensFromTheWholeRow |
| 滿了的時候 | 按鈕停用，下面寫「選取最多5張照片。」 | 有：`photosPicker` 滿了就選不了，那一句一直在照片上面 | 只變淡，看不出為什麼不能按 | 從 iOS 推導：`photosPicker` 的同一句（`peoplepicker-ios-photos`）；實測：disabled-words；測試：testPhotoPickerStopsAtTheLimit；位置：跟 `photosPicker` 一樣，在照片上面，由 `footer` 排（`peoplepicker-ios-photos`） |
| 檔案選太多 | 加入前幾個，再跳出提醒 | 有：`fileImporter` 選幾個就收幾個，不能設上限 | 不能超過上限，也要說哪些沒加入 | 從 iOS 推導：`photosPicker` 的 `maxSelectionCount` 到了上限就選不了；測試：testPhotoPickerStopsAtTheLimit；位置：跟 `photosPicker` 不一樣，它把上限寫在照片上面；選檔案的畫面是 iOS 的，不能加字，所以用 iOS 的提醒 |
| 不能用相機時 | iOS 的提醒，「無法取用相機」「你可以在「設定」中啟用相機取用權限。」和「前往「設定」」，三句都是 iOS 自己的字 | 有：直接打開相機，只有黑色的畫面，沒有說為什麼 | 說出發生什麼事和怎麼辦 | Apple 規範：[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)「describe what happened, the context in which it happened, and why」；測試：testWordsOfPhotosPicker |

## 無障礙

- 圖庫和相機的照片，`name` 都是「照片」。加上號碼再給 `AttachmentThumbnail`，「照片1」「照片2」，不然每一顆叉叉都讀「移除照片」，聽不出是哪一張；選來的檔案用自己的檔名。[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Provide alternative labels for all key interface elements」
- 只放圖示時，[名稱仍然讀得到](https://developer.apple.com/documentation/swiftui/labelstyle/icononly)。

## 參考

- Apple：[PhotosPicker](https://developer.apple.com/documentation/photosui/photospicker)、[Bringing Photos picker to your SwiftUI app](https://developer.apple.com/documentation/photokit/bringing-photos-picker-to-your-swiftui-app)、[Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)
