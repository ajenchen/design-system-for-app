# Badge

一個小數字，說有東西等人看。層級：**原生**，系統的 `.badge(_:)`。顏色、位置、旁白由 iOS 決定，元件庫沒有加東西。

## 何時不用

- app 圖示上的數字不是「幾則還沒看的通知」（[Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)「Don’t use a badge to convey numeric information that isn’t related to notifications」）。
- 紅底數字到處都放：只留給要緊的事（[Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)「Reserve badges for critical information so you don’t dilute their impact and meaning」）。數還沒看的，看過就少；數等人處理的，處理完才少；零就不見（[Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)「Keep badges up to date」）。

## 怎麼用

```swift
Tab("訊息", systemImage: "message") { … }
    .badge(count)

NavigationLink(value: place) {
    Label("攝影棚", systemImage: "camera").badge(12)      // 寫在連結裡面，數字才在箭頭前面
}
Label("逾期沒還", systemImage: "exclamationmark.circle").badge(2).badgeProminence(.increased)
```

| 放哪裡 | 用什麼 | iOS 的來源 |
|---|---|---|
| 分頁、工具列、清單列、選單 | `.badge(數量)` | [`badge(_:)`](https://developer.apple.com/documentation/swiftui/view/badge(_:)-6k2u9)「Badges appear in list rows, tab bars, toolbar items, and menus」 |
| 清單列，等人處理的 | 再加 `.badgeProminence(.increased)` | [`badgeProminence(_:)`](https://developer.apple.com/documentation/swiftui/view/badgeprominence(_:))「from the passive number of items in a container to the number of required actions」 |

## 不是 iOS 給的

全部是 iOS 給的。

## 無障礙

- 帶點的圖示，例如 `bell.badge`，旁白不會讀出點。名稱要寫出來：「通知，有新的」（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Provide alternative labels for all key interface elements.」）。
