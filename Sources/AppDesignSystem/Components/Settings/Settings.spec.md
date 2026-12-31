# Settings

帳號、少數會長期影響 app 的選擇，以及說明和版本。層級：**原生**，用 `Form`、`Toggle`、`Picker`、`NavigationLink` 排出來。不做成一個元件：每個產品的設定都不一樣。

## 哪些放這裡

有自己的設定才做這一頁和它的入口，不是每個產品都要有（Settings：「When necessary, you can provide a custom settings area within your app or game to offer general settings that affect your overall experience」）。設定越少越好（Settings：「Minimize the number of settings you offer」）。

| 選項 | 放哪裡 | 依據 |
|---|---|---|
| 很少改、影響整個 app（常用的取件地點） | 這裡 | Settings：「Put general, infrequently changed settings in your custom settings area」 |
| 只影響一個畫面（排序、顯示哪些欄位） | 那個畫面 | Settings：「prefer letting people modify task-specific options without going to your settings area」 |
| 字級、深色、語言、通知聲音 | iOS 的「設定」。不重做，給一顆「前往「設定」」 | Settings：「Respect people’s systemwide settings and avoid including redundant versions of them」；Writing：「provide a direct link or button, rather than trying to describe its location」 |
| app 自己猜得到的 | 不問，直接給好的預設值 | Settings：「Avoid using settings to ask for setup information you can get in other ways」 |

## 順序

跟 [TestFlight 的「Settings」](https://apps.apple.com/tw/app/id899247664)和 iOS 的「設定」一樣，人在最上面（第4張圖；`settings-root`）；最少用到的在最後：

| 第幾組 | 放什麼 |
|---|---|
| 1. 帳號 | 頭像、名稱、電子郵件，點進去是帳號頁。沒登入時同一列是「登入」和為什麼需要，點進去是登入的那一頁 |
| 2. 照主題分組的設定 | 借用、通知 |
| 3. 關於 | 使用說明、新功能、隱私權政策、版本。歡迎畫面只出現一次，要再看就在這裡（`Welcome.spec.md`） |

## 怎麼用

```swift
Form {
    Section { NavigationLink(value: Page.account) { ItemRow("許家禾", subtitle: email) { Avatar(…) } } }
    Section("借用") {
        Picker("常用的取件地點", selection: $place) { … }
        Toggle("把歸還日加入行事曆", isOn: $addsToCalendar)
    }
    Section {
        Toggle("歸還前提醒", isOn: $reminds)
        Button("前往「設定」") { openURL(notificationSettings) }      // UIApplication.openNotificationSettingsURLString
    } header: { Text("通知") } footer: { Text("聲音和顯示方式在iOS的「設定」裡改。") }
}
```

- 選了馬上有效，關掉再打開還在：值不放在面板裡，用 [`@AppStorage`](https://developer.apple.com/documentation/swiftui/appstorage)「A property wrapper type that reflects a value from UserDefaults」。
- 看名稱不懂才在下面加說明。Writing：「If the setting label isn’t enough, add an explanation」。
- 通知用 `openNotificationSettingsURLString`，其他用 [`openSettingsURLString`](https://developer.apple.com/documentation/uikit/uiapplication/opensettingsurlstring)。
- 要先答應才能用的：`PermissionRequest.spec.md`。

## 刪除帳號

- 能在 app 裡註冊，就要能在 app 裡刪除。Managing accounts：「you must also help them delete it, not just deactivate it」。
- 自己一列，不藏在說明或隱私權政策裡。Managing accounts：「Make the link easy to discover」。
- 先說刪掉什麼、多久完成，完成時通知。Managing accounts：「Tell people when account deletion will complete, and notify them when it’s finished」。
- 用紅字的按鈕，不做成主要按鈕。Buttons：「Don’t assign the primary role to a button that performs a destructive action」。按下去再問一次，見 `Alert.spec.md`。
- 用 Apple 登入的帳號，同時撤銷 Apple 給的權杖。Managing accounts：「you revoke the associated tokens when they delete their account」。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `entry` | 找到自己的帳號和設定 | [TestFlight](https://apps.apple.com/tw/app/id899247664)右上角自己的照片（第1張圖）；「健康」右上角的「個人檔案」（`health-root`、`health-profile`） | 入口 | — |
| `overview`、`longest` | 知道現在用誰的帳號，點了去改 | [TestFlight 自己的「Settings」](https://apps.apple.com/tw/app/id899247664)最上面的那一列（第4張圖）；點了去改，是「設定」的那一列（[登入和管理「Apple帳號」](https://support.apple.com/zh-tw/guide/iphone/iph76e54c61e/ios)） | 帳號那一列；組的順序 | 「健康」（`health-profile`） |
| `signed-out` | 還沒登入，要知道去哪裡登入、登入能做什麼 | 「設定」最上面的「Apple帳號」（`settings-root`） | 帳號那一列 | — |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 入口 | 有設定的產品才有：第一個分頁右上角自己的照片，沒有照片是姓名縮寫：`Avatar(…, size: .bar)` 放在 `ToolbarItem` 裡，加 `.sharedBackgroundVisibility(.hidden)`，不隨字級放大，旁白讀「個人檔案」。沒登入是符號 `person.fill`。打開成面板，左上角「關閉」。其他分頁不放 | 沒有 | 有設定的產品都放在同一個地方 | 從 iOS 推導：[TestFlight](https://apps.apple.com/tw/app/id899247664)右上角的照片（第1張圖），寬44，沒有玻璃，跟 iOS 標題列的按鈕一樣大，字最大時也是44（`contacts-list-largest`）；「健康」也是點「[你的照片或姓名縮寫](https://support.apple.com/zh-tw/guide/iphone/iph08022b194/ios)」，沒登入時是符號（`health-root`），第一個分頁「摘要」有，「分享」的右上角是空的（`health-empty-page`）；測試：testHealth；畫面：`health-root`、`health-profile`；位置：跟 TestFlight 和「健康」一樣，人在右上角，打開後「關閉」在左上角（[第1張和第4張圖](https://apps.apple.com/tw/app/id899247664)、`health-root`、`health-profile`） |
| 帳號那一列 | `ItemRow`：頭像、名稱、電子郵件，箭頭由 `NavigationLink` 給。名稱不加粗 | 沒有 | 跟 app 裡其他的列同一種排法 | 從 iOS 推導：[TestFlight 的「Settings」](https://apps.apple.com/tw/app/id899247664)（第4張圖），頭像約42，字是一般的大小和粗細；測試：testSettings；畫面：`settings-root`；位置：跟 TestFlight 一樣，頭像在字的前面（[第4張圖](https://apps.apple.com/tw/app/id899247664)）；位置：跟「設定」一樣，說明在名稱下面，箭頭在最右邊（`settings-root`） |
| 組的順序 | 帳號、照主題分組、關於 | 沒有 | 最常找的先看到 | 從 iOS 推導：TestFlight、「設定」和「健康」都是人在最上面；其他照 [Layout](https://developer.apple.com/design/human-interface-guidelines/layout)「place the most important items near the top and leading side of the window or display」；測試：testSettings、testHealth；畫面：`settings-root`、`health-profile`；位置：跟「設定」一樣，帳號在最上面（`settings-root`）；位置：跟「設定」的「關於本機」不一樣，它是「一般」的第一列（`settings-general`），我們的「關於」是少用的說明和版本，照上面那一句放最後 |

## 無障礙

全部是系統的列，旁白讀的就是寫在列上的名稱，所以每一列都有名稱。只有圖示的按鈕另外寫（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「System-provided controls have generic labels by default, but you should provide more descriptive labels that convey your app’s functionality」）。

## 參考

- Apple：[Settings](https://developer.apple.com/design/human-interface-guidelines/settings)、[Managing accounts](https://developer.apple.com/design/human-interface-guidelines/managing-accounts)、[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)、[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)、[openNotificationSettingsURLString](https://developer.apple.com/documentation/uikit/uiapplication/opennotificationsettingsurlstring)
