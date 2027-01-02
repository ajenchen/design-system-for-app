# DatePicker

選日期、時間，或兩個一起選。層級：**原生**，直接用系統的 `DatePicker` 和 `MultiDatePicker`。清單和表單裡用兩個小元件（**原生加固定組法**）：`DatePickerRow` 就是系統的 `DatePicker`，補上最大字級的缺口；`OptionalDatePicker` 處理「可以沒有日期」。

## 怎麼用

| 情況 | 寫法 |
|---|---|
| 表單和清單裡 | `DatePickerRow("取件日", selection: $date, in: today..., displayedComponents: .date)`，參數跟[系統的](https://developer.apple.com/documentation/swiftui/datepicker)一樣 |
| 月曆要一直開著 | 系統的 `DatePicker` 加 [`.datePickerStyle(.graphical)`](https://developer.apple.com/documentation/swiftui/graphicaldatepickerstyle)。放在 `.rows(.fromTop)` 的清單裡，再加 `.labeledContentStyle(.automatic)`，不然月曆會往下掉出那一列；`DatePickerRow` 和 `OptionalDatePicker` 自己會加（測試：testDatesStayInTheirRows） |
| 不連續的好幾天 | 系統的 [`MultiDatePicker`](https://developer.apple.com/documentation/swiftui/multidatepicker)，加 `.tint(.accentColor)` |
| 可以沒有日期 | `OptionalDatePicker("歸還日", selection: $date)`，`date` 是 `Date?` |
| 開始和結束 | 兩列，跟[行事曆](https://support.apple.com/zh-tw/guide/iphone/iph3d110f84/ios)一樣。改開始時，結束用 `following(_:to:)` 一起移動；app 自己設了日曆或時區，照 Writing「日期和數字」傳 |
| 唯讀，跟上面的日期放在一起 | `LabeledContent("歸還日", value: date, format: .dateTime.year().month().day())`：跟它們一樣有年份，今年的也寫，「行事曆」的行程也是（`calendar-event`）。其他地方用 `date.dayText()`，見 Writing |

```swift
DatePickerRow("開始", selection: $start, displayedComponents: .date)
DatePickerRow("結束", selection: $end, in: start..., displayedComponents: .date)
// 掛在外面的 Section：
.onChange(of: start) { old, new in end = end.following(old, to: new) }
```

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `optional` | 決定一件事要不要有日期 | 「提醒事項」的[日期和時間](https://support.apple.com/zh-tw/guide/iphone/iph88463e18/ios) | 可以沒有日期 | — |
| `range` | 決定從哪一天到哪一天 | 「行事曆」的新增行程（`calendar-new`） | 開始和結束 | — |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 窄的一列放不下的日期，第三級輔助使用字級起 | 系統的另一種樣式 `.graphical`，名稱下面直接是月曆。放得下的一列照用 iOS 的，iPad 的面板裡也是（測試：testDateOfIOSWhereItFits） | 有：`.compact`，日期在一行，點了月曆浮在旁邊 | 日期比它的位置寬，名稱被推出左邊，第四級起切掉 | iOS 壞掉：iosfaults-date-too-wide |
| 好幾天的月曆，換月份的箭頭 | 主色，寫 `.tint(.accentColor)` | 有：`MultiDatePicker` 不加就是系統的藍，app 換主色也不變。`DatePicker` 的月曆自己會跟著主色 | 兩種月曆要一樣 | 使用者：主色；實測：several-dates-arrow |
| 可以沒有日期 | `OptionalDatePicker`：系統的 `Toggle`，選好的日期是它的第二行，用主色；點那一列，下面打開月曆，只選時間的是滾輪。日期的字是 `footnote`，高 16，離名稱 2，名稱到那一列的下緣 33 | 沒有：`DatePicker` 一定要有日期 | 到期日常常是選填 | 從 iOS 推導：「提醒事項」的日期和時間；測試：testDateThatMayBeMissing；實測：optional-date-height、optional-date-below-name、optional-date-name-to-row-end；位置：跟「提醒事項」一樣，日期在名稱下面，開關在最後面（[圖](https://support.apple.com/zh-tw/guide/iphone/iph88463e18/ios)） |
| 開始和結束 | 兩列，改開始時結束一起移動。RelativeDatePicker 的「指定範圍」也是 | 沒有：沒有選一段日期的月曆 | 長度不變，也不會顛倒 | 從 iOS 推導：「行事曆」的新增行程也是兩列，改了開始的日子，結束就跟著到同一天；測試：testCalendarMovesTheEnd、testEndMovesWithStart；位置：跟「行事曆」一樣，開始在上、結束在下，日期在列尾（`dates-calendar-start-moved`） |

iPhone 上第一級輔助使用字級時，寫成短的日期（2027/3/9）會往內縮，不跟名稱對齊。那一級是系統的 `DatePicker` 自己排的，我們沒有加東西，所以不改（模擬器的畫面：`datepicker-longest`）。
