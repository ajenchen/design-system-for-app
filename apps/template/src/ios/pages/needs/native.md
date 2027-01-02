這些不做成元件：iOS 已經有完整的畫面或框架，直接用。

### 內容

| 要做的事 | 用什麼 |
|---|---|
| 放影片 | [`VideoPlayer`](https://developer.apple.com/documentation/avkit/videoplayer)，播放的按鈕都有 |
| 放聲音 | [`AVAudioPlayer`](https://developer.apple.com/documentation/avfaudio/avaudioplayer)，沒有畫面，播放鈕自己放，符號照 `Icon` |
| 在 app 裡看網頁 | 自己的網頁用 [`WebView`](https://developer.apple.com/documentation/webkit/webview-swift.struct)；別人的網站用 [`SFSafariViewController`](https://developer.apple.com/documentation/safariservices/sfsafariviewcontroller)，有閱讀器和自動填寫 |
| 在地圖上標出一個地點 | [`Map`](https://developer.apple.com/documentation/mapkit/map)，要帶路時[打開「地圖」](https://developer.apple.com/documentation/mapkit/mkmapitem/openinmaps(launchoptions:)) |
| 一個月的月曆，標出哪幾天有事 | [`UICalendarView`](https://developer.apple.com/documentation/uikit/uicalendarview) |
| 一來一往的對話 | 傳訊息給人用系統的[訊息畫面](https://developer.apple.com/documentation/messageui/mfmessagecomposeviewcontroller)；討論一筆資料用 `Comment`。iOS 沒有給 app 用的對話泡泡 |
| 寄電子郵件 | [`MFMailComposeViewController`](https://developer.apple.com/documentation/messageui/mfmailcomposeviewcontroller)，先用 `canSendMail()` 確認這台裝置能寄 |

### 輸入

| 要做的事 | 用什麼 |
|---|---|
| 簽名、手寫 | [`PKCanvasView`](https://developer.apple.com/documentation/pencilkit/pkcanvasview)，手指和 Apple Pencil 都可以 |
| 畫圖，再加形狀、圖片和文字 | [PaperKit](https://developer.apple.com/documentation/paperkit) |
| 錄音 | [`AVAudioRecorder`](https://developer.apple.com/documentation/avfaudio/avaudiorecorder)，先用 `PermissionRequest` 問麥克風 |
| 掃描條碼、QR Code 和文字 | [`DataScannerViewController`](https://developer.apple.com/documentation/visionkit/datascannerviewcontroller)，先用 `PermissionRequest` 問相機 |
| 選顏色 | [`ColorPicker`](https://developer.apple.com/documentation/swiftui/colorpicker) |
| 貼上別處拷貝的東西 | [`PasteButton`](https://developer.apple.com/documentation/swiftui/pastebutton) |
| 從聯絡人選一個人 | [`CNContactPickerViewController`](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller)，不用問權限 |
| 加入手機的行事曆 | [`EKEventEditViewController`](https://developer.apple.com/documentation/eventkitui/ekeventeditviewcontroller)，先填好，使用者改完再存 |
| 把東西拖到別的地方，或別的 app | [`draggable` 和 `dropDestination`](https://developer.apple.com/documentation/swiftui/adopting-drag-and-drop-using-swiftui) |
| 拖著換卡片和格子的順序 | [`reorderable()`](https://developer.apple.com/documentation/swiftui/reordering-items-in-lists-stacks-grids-and-custom-layouts)，iOS 27 才有；清單用 `List/edit` |

### 系統

| 要做的事 | 用什麼 |
|---|---|
| 買東西、訂閱、管理訂閱 | [`ProductView`](https://developer.apple.com/documentation/storekit/productview)、[`SubscriptionStoreView`](https://developer.apple.com/documentation/storekit/subscriptionstoreview)、[`manageSubscriptionsSheet`](https://developer.apple.com/documentation/swiftui/view/managesubscriptionssheet(ispresented:)) |
| 沒有網路時先存著，之後再同步 | 自己的資料用 [SwiftData](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices)，在 Xcode 開啟 iCloud 和背景更新後會自己同步；送到伺服器的用 [`waitsForConnectivity`](https://developer.apple.com/documentation/foundation/urlsessionconfiguration/waitsforconnectivity)，等有網路再送。畫面用 `Notice` 說還沒送出 |
| 用 Face ID 或 Touch ID 解鎖 | [`LAContext`](https://developer.apple.com/documentation/localauthentication/logging-a-user-into-your-app-with-face-id-or-touch-id)，不能用的時候改用密碼 |
| 推播通知和提醒 | [User Notifications](https://developer.apple.com/documentation/usernotifications)，先用 `PermissionRequest` 問 |
| 主畫面和鎖定畫面的小工具 | [WidgetKit](https://developer.apple.com/documentation/widgetkit) |
| 正在進行的事，隨時看得到進度 | [ActivityKit](https://developer.apple.com/documentation/activitykit)（即時動態） |
| 在 Spotlight 找到 app 裡的東西 | [`IndexedEntity`](https://developer.apple.com/documentation/appintents/making-app-entities-available-in-spotlight) |
| 用 Siri 和「捷徑」做 app 裡的事 | [App Intents](https://developer.apple.com/documentation/appintents) |
| iPad 的選單列和鍵盤快速鍵 | [`commands`](https://developer.apple.com/documentation/swiftui/building-and-customizing-the-menu-bar-with-swiftui)、[`keyboardShortcut`](https://developer.apple.com/documentation/swiftui/view/keyboardshortcut(_:modifiers:)) |
| iPad 同時開好幾個視窗 | [`WindowGroup`](https://developer.apple.com/documentation/swiftui/windowgroup)，在 Info.plist 開啟 `UIApplicationSupportsMultipleScenes` |
