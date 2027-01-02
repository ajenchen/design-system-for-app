# PermissionRequest

跟人要系統權限：通知、相機、照片、位置。層級：**原生**。詢問的對話框是系統的；說明用 `WelcomePage`，被拒絕後用 `ContentState`，或那一組的說明。沒有新的元件。

## 真的要權限嗎

| 要做的事 | 做法 | 依據 |
|---|---|---|
| 選照片 | `PhotosPicker`，不用權限 | Selecting photos：「Displaying the photo library doesn’t need user permission」 |
| 選一位聯絡人 | `CNContactPickerViewController`，不用權限 | CNContactPickerViewController：「The app using contact picker view does not need access to the user’s contacts」 |
| 用一次目前位置 | `LocationButton`，按了只給這一次。加 `.tint(.accentColor)`，不加就是系統的藍，不跟著主色；加 `.font(.body)`，不加字就不跟著文字大小變（測試：testLocationButtonGrowsWithTheText） | Privacy：「Consider using the location button to give people a lightweight way to share their location for specific app features」 |
| 收提醒、在 app 裡拍照、掃描 | 要權限，見下 | Requesting authorization to capture：「the user must explicitly grant permission for each app to access the camera and microphone」 |

## 怎麼問

```swift
Toggle("歸還前提醒", isOn: $reminds)
    .onChange(of: reminds) {
        guard reminds else { return }
        Task { explains = await center.notificationSettings().authorizationStatus == .notDetermined }
    }

.sheet(isPresented: $explains) {
    WelcomePage("快到期時通知你", message: "到期前一天\(reminder, format: .dateTime.hour().minute())通知一次，還來得及安排或延長。", picture: SampleNotification()) {
        Button("繼續") { Task { try? await center.requestAuthorization(options: [.alert, .sound]); close() } }
    }
    .interactiveDismissDisabled()
}
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 什麼時候問 | 按下需要它的功能時：開啟「歸還前提醒」才問通知，按「拍照」才問相機 | Privacy：「wait to request permission until people actually use an app feature that requires access」 |
| 問過的 | iOS 只問一次。先看 `notificationSettings()`，相機是 `AVCaptureDevice.authorizationStatus(for: .video)`：是 `.notDetermined` 才問，要先說明的這時才打開面板；允許過的直接做，拒絕過的照「被拒絕之後」 | Asking permission to use notifications：「Subsequent authorization requests don’t prompt the person.」 |
| 第一次打開 app 時 | 不問，除非沒有它整個 app 都不能用 | Privacy：「Avoid requesting permission at launch unless the data or resource is required for your app to function」 |
| 要不要先說明 | 一看就懂的（按了「拍照」）不說明；會想知道為什麼的（通知）先給一張面板 | Privacy：「If it’s essential to provide additional details, you can display a custom screen or window before the system alert appears」 |
| 說明的按鈕 | 只有一顆「繼續」，不寫「允許」，沒有關閉 | Privacy：「Include only one button and make it clear that it opens the system alert」 |
| 說明的內容 | 圖畫通知來的時候的樣子，跟「提醒事項」一樣（模擬器的畫面：`permission-notifications`）。不畫系統對話框的樣子，不用箭頭指它，不給好處 | Privacy：「Some examples are offering incentives, displaying a screen or window that looks like a request, displaying an image of the alert, and annotating the screen behind the alert」。這是「追蹤」那一段禁止的，每一種權限都照做 |
| `Info.plist` 的用途說明 | 完整的一句話，有句號：「拍下器材損壞的地方，附在報修單上。」 | Privacy：「Aim for a brief, complete sentence that’s straightforward, specific, and easy to understand」 |

## 被拒絕之後

| 情況 | 用 | 依據 |
|---|---|---|
| 這個畫面什麼都不能做 | `.contentState(.noPermission(…))`：少了什麼、「前往『設定』」、另一條路 | Writing：「Provide clear next steps on any blank screens」 |
| 只有幾個選項不能用 | 開關變淡，名稱不變，iOS 的 `Toggle` 停用時就是這樣（`itemrow-unavailable-ios`）；「設定」的名稱也會變淡。那一組下面的說明寫要開啟什麼，後面接連結「前往「設定」」，由 `Section` 排。不當成警告。選單裡的「拍照」沒有地方寫，所以不變淡，按了才說，見 PhotosPicker 規格的「不能用相機時」 | 「設定」裡「行事曆」的那一頁，沒有開啟Siri時；模擬器的畫面：`values-settings-app-2` |
| 整頁都能用，只是少了一樣（地圖不知道人在哪裡） | 最上面一行字說少了什麼，按了去「設定」。不當成警告 | 「地圖」最上面的「已關閉「定位服務」」，離安全區域14；模擬器的畫面：`maps-root`。模擬器量不到：元件庫沒有地圖的頁面可以比 |
| 回到 app | 重新檢查一次，開啟了就自己恢復 | Asking permission to use notifications：「People can change your app’s authorization settings at any time」 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `explain` | iOS 問之前，先知道為什麼要這個權限 | 「提醒事項」問通知之前的那一頁（`permission-notifications`） | 圖、標題、那一句話和按鈕的位置 | — |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 圖、標題、那一句話和按鈕的位置 | 「提醒事項」問通知之前的那一頁；實測：permission-title-height、permission-title-top、permission-title-sentence、permission-title-middle、permission-button-width、permission-button-below、permission-button-width-duo | 圖在上面；`title` 粗體從面板的 48% 開始，矮的面板（打開的 iPhone Duo）從 46.5%，一行高 34；灰色的 `title2` 在它下面 4；兩個都離中線 0；按鈕寬 326，寬的面板（iPad、打開的 iPhone Duo）是 360，離面板的下緣 38 |
| 最大字級的按鈕 | 同一頁，換到 iOS 27.3 以前量的；27.3 的最大字級，三種裝置各試了幾次，這一頁都沒有出現；實測：permission-sentence-button | 圖一樣占面板的 44%，按鈕跟在那一句話後面 16，一起捲動。一打開可能還看不到按鈕，iOS 也一樣，往上捲就看得到 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 問之前的說明畫面 | 只有一顆「繼續」，不能往下拉關掉 | 有：面板可以往下拉關掉 | 看完一定要到系統的對話框，由人在那裡決定 | Apple 規範：[Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)「don’t provide a way for people to leave the screen or window without viewing the system alert」；測試：testExplanationStays |
| 標題和那一句的左右 | 至少留 72 | 有：看得出最多留 74.8（「提醒事項」的那一句，最長的一行 252.3，面板 402），看不出最少：短的字 iOS 會讓每一行一樣長 | 「提醒事項」的那一句，在它的三種面板上折的行數才跟它一樣：3、2、2 | 從 iOS 推導：`permission-notifications`；測試：testSentenceHasItsRoom；位置：跟「提醒事項」一樣，在圖的下面、對中間（`permission-notifications`） |
| iPad 的面板多大 | 系統給每個 `.sheet` 的大小，寬580，標題從 46.5% 開始 | 有：「提醒事項」把自己的這一頁設成 624×840，標題從 48% 開始 | 跟同一個 app 別的面板一樣大；字放大到放不下，就往上捲 | Apple 規範：[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)「Each style uses a default size for the sheet, centering its content on top of a dimmed background view and providing a consistent experience.」；畫面：`permission-notifications`；位置：由系統放在螢幕中間 |

## 參考

- Apple：[Selecting photos](https://developer.apple.com/documentation/photokit/selecting-photos-and-videos-in-ios)、[CNContactPickerViewController](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller)、[Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)、[Requesting authorization to capture](https://developer.apple.com/documentation/avfoundation/requesting-authorization-to-capture-and-save-media)、[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)、[Asking permission to use notifications](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications)
