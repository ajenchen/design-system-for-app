# Table

一列有好幾個欄位、要直的比較的資料。層級：**原生**，直接用系統的 [`Table`](https://developer.apple.com/documentation/swiftui/table)。

## 何時用

- 要照不同的欄排序和比較（[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「use a table to represent various characteristics or attributes of the data in separate, sortable columns」）。

## 怎麼用

```swift
@State private var order = [KeyPathComparator(\Loan.dueDate)]
@Environment(\.horizontalSizeClass) private var width
@Environment(\.dynamicTypeSize) private var textSize

let isNarrow = width == .compact || textSize.isAccessibilitySize

Table(loans, sortOrder: $order) {
    TableColumn("器材", value: \.name) { loan in
        if isNarrow {
            ItemRow(loan.name, subtitle: "\(loan.person) · 期限\(loan.due)") { … }
        } else {
            Text(loan.name)
        }
    }
    TableColumn("狀態", value: \.status) { … }
    TableColumn("借幾天", value: \.days) { Text($0.days, format: .number) }
        .alignment(.numeric)
}
.environment(\.horizontalSizeClass, isNarrow ? .compact : width)
```

| 項目 | 規則 | iOS 的來源 |
|---|---|---|
| 窄的畫面 | 第一欄多放幾件事。看 `horizontalSizeClass`，不看裝置 | [Table](https://developer.apple.com/documentation/swiftui/table)「you can customize the first column to show more information」 |
| 欄名 | 名詞或很短的詞，後面沒有標點 | [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「Use nouns or short noun phrases」 |
| 排序 | 資料自己重排，系統只畫箭頭 | [Table](https://developer.apple.com/documentation/swiftui/table)「the table itself doesn’t perform a sort operation」 |
| 窄的畫面，排序 | 沒有欄名可以點，改在「更多」裡：能排序的每一欄各一項，見 Menu 規格的「排序」 | 「檔案」（模擬器的畫面：`files-menu`） |
| 一格裡的顏色 | 狀態用 `Tag`，東西的圖用 `Avatar`：那一列選到變藍時，它們自己跟著變。字不另外上色，`ColorToken` 也不用：選好幾列時，字聽不到自己在藍底上（`iosfaults-chosen-rows`） | [`backgroundProminence`](https://developer.apple.com/documentation/swiftui/environmentvalues/backgroundprominence)「The property can be read and used for custom styled elements」；測試：testAllWordsOfChosenRowsCanBeRead |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 很大的字 | iPad 上也只剩第一欄 | 有：每一欄都留著 | 欄很窄，字會被截斷 | 從 iOS 推導：字變大時減少欄數（[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「Reduce the number of columns when the font size increases to avoid truncation and enhance readability」），用 iOS 窄畫面的一欄；測試：testColumnsInFiles；位置：不放東西 |
