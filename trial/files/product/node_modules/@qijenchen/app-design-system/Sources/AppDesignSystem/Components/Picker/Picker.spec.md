# Picker

從一組固定的選項裡選一個。層級：**原生**，直接用系統的 `Picker`，只決定用哪一種樣式。

| 選項 | 樣式 | 依據 |
|---|---|---|
| 看名字就知道 | 不寫，就是 `.menu` | [Apple](https://developer.apple.com/documentation/swiftui/navigationlinkpickerstyle)：「prefer the default menu style」 |
| 很多個 | `.navigationLink`，換到下一頁選 | [Apple](https://developer.apple.com/documentation/swiftui/navigationlinkpickerstyle)：「Consider the navigation link style when you have a large number of options」 |
| 看名字還不夠，要說明 | 一樣是 `.menu`。每個選項的說明寫在這一組下面（`footer`），由 `Section` 排，跟「設定」的「螢幕縮放」一樣（模擬器的畫面：`values-settings-appearance-2`） | [Apple](https://developer.apple.com/design/human-interface-guidelines/pop-up-buttons)：「You can also display explanatory text below the list to help people understand how the options work.」 |
| 五個以內，名字都很短，切換後內容跟著變 | `.segmented`，見 `SegmentedControl` | [Apple](https://developer.apple.com/design/human-interface-guidelines/segmented-controls)：「no more than about five segments on iPhone」 |
| 猜得到上下是什麼的數字 | `.wheel` | [Apple](https://developer.apple.com/design/human-interface-guidelines/pickers)：「It’s best when people can predict what the hidden values are」 |
| 非常多，要搜尋；或從伺服器拿 | 不用 `Picker`，用 `SelectionList` | [Apple](https://developer.apple.com/design/human-interface-guidelines/pickers)：「if you need to present a very large set of items, consider using a list or table」 |

## 怎麼用

```swift
Picker("取件方式", selection: $delivery) {
    ForEach(Delivery.all) { Text($0.name).tag($0.id) }
}
```

- 先選好一個多數人會選的（[Apple](https://developer.apple.com/design/human-interface-guidelines/pop-up-buttons)：「make the default selection an item that most people are likely to want」）。
- 選項照猜得到的順序排（[Apple](https://developer.apple.com/design/human-interface-guidelines/pickers)：「Use predictable and logically ordered values.」）。
- 可以不選時，第一個選項是「無」，跟「行事曆」的「提示」一樣（模擬器的畫面：`calendar-event`）：

```swift
Picker("協助人員", selection: $helper) {          // helper 是 Person.ID?
    Text("無").tag(Person.ID?.none)
    ForEach(people) { Text($0.name).tag(Optional($0.id)) }
}
```

## 不是 iOS 給的

全部是 iOS 給的。
