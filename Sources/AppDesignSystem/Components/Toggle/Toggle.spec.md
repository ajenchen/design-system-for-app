# Toggle

開啟或關閉一件事，切換後立刻生效。層級：**原生**，直接用系統的 `Toggle`。只多一個樣式 `.checkmark`（**原生加固定組法**）：點一列就選，列尾打勾，可以選好幾個。

| 情況 | 用什麼 |
|---|---|
| 清單裡的一列 | `Toggle`（[Apple](https://developer.apple.com/design/human-interface-guidelines/toggles)：「Use the switch toggle style only in a list row.」） |
| 清單外面，例如標題列的「喜好項目」 | `.toggleStyle(.button)`（[Apple](https://developer.apple.com/design/human-interface-guidelines/toggles)：「Outside of a list, use a button that behaves like a toggle, not a switch.」） |
| 從幾個裡選一個 | `Picker`（[Apple](https://developer.apple.com/design/human-interface-guidelines/toggles)：「choosing from a list of items — use a different component」） |
| 從少數幾個裡選好幾個 | `.toggleStyle(.checkmark)`（[Apple](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)：「adding an image — such as a checkmark — indicating that the item is selected」） |
| 一項一項做完的檢查表，例如巡檢 | 元件庫沒有，先問使用者。每一列前面放圓圈，還沒做的是空心的，跟「提醒事項」一樣（[使用手冊](https://support.apple.com/zh-tw/guide/iphone/iph3fb74d597/ios)：「點一下項目旁邊的空心圓圈來將項目標示為已完成」） |

## 怎麼用

```swift
Section {
    Toggle("歸還前提醒", isOn: $remindsMe)
} footer: {
    Text("到期前一天\(reminder, format: .dateTime.hour().minute())通知一次。")
}

@State private var chosen: Set = ["星期三"]

ForEach(days, id: \.self) { day in
    Toggle(day, isOn: $chosen.holds(day))       // 在不在 chosen 裡；DisclosureGroup(isExpanded:) 也這樣寫
}
.toggleStyle(.checkmark)
```

- 說明寫在區段下面，由 `Section` 排，跟「設定」的「減少透明度」一樣（模擬器的畫面：`settings-text-size`）。名稱下面的第二行只寫現在的設定，跟「提醒事項」的日期一樣，見 `OptionalDatePicker`。
- 同一個區段的列，全部有圖示或全部沒有，跟「設定」一樣（模擬器的畫面：`settings-root`、`settings-text-size`）。
- 不加 `.tint`（[Apple](https://developer.apple.com/design/human-interface-guidelines/toggles)：「Change the default color of a switch only if necessary.」）。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 在表單裡選好幾個 | `.checkmark`：點整列，列尾打勾 | 沒有：`Picker` 只能選一個，編輯模式要先進入選取狀態 | 少數幾個選項要能直接複選 | Apple 規範：[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)，列出選項的清單「adding an image — such as a checkmark — indicating that the item is selected」；實測：checkmark-width、checkmark-to-edge |
