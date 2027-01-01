# GroupBox

把相關的幾樣東西框在一起，也就是一般說的「卡片」。層級：**原生**，直接用 [`GroupBox`](https://developer.apple.com/documentation/swiftui/groupbox)。

## 先問：是不是該用清單

| 內容 | 用什麼 |
|---|---|
| 文字 | [`List`](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)。它的 `Section` 自己就有底 |
| 靠圖片認的東西 | [`LazyVGrid`](https://developer.apple.com/design/human-interface-guidelines/collections) 加 `Photo` |
| 清單外面，幾樣有關係的東西 | [`GroupBox`](https://developer.apple.com/design/human-interface-guidelines/boxes) |

## 怎麼用

```swift
GroupBox("做一個書架") {
    Text("\(workshop.start, format: .dateTime.year().month().day().weekday().hour().minute())，木工坊。")
        .frame(maxWidth: .infinity, alignment: .leading)
}
```

## 規則

- Apple 的 [Boxes](https://developer.apple.com/design/human-interface-guidelines/boxes)：
  - 框比畫面小很多。快跟畫面一樣大時，框就分不出什麼了。
  - 框裡不再放框，用留白和對齊分開。
  - 標題短短一句，說框裡是什麼，不加句號。
  - 內容跟標題從同一邊開始。內容比框窄時，`GroupBox` 把它放在中間，所以寫 `.frame(maxWidth: .infinity, alignment: .leading)`；`LabeledContent` 本來就跟框一樣寬，不用寫。Apple 的 [Layout](https://developer.apple.com/design/human-interface-guidelines/layout)：「Align elements to make them easier to scan」。
  - 不換底色。iOS 的框用次要的背景色，所以放在一般的白底頁面，不放在清單的灰底上。

## 不是 iOS 給的

全部是 iOS 給的。

## 參考

- Apple：[Boxes](https://developer.apple.com/design/human-interface-guidelines/boxes)、[GroupBox](https://developer.apple.com/documentation/swiftui/groupbox)
