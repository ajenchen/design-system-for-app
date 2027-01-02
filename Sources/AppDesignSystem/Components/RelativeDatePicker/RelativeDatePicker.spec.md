# RelativeDatePicker

在過濾條件裡選一段日期。「提醒事項」的智慧型列表[也能照日期過濾](https://support.apple.com/zh-tw/guide/iphone/iphe882772ed/ios)，選項的名稱跟它一樣。層級：**原生加固定組法**：系統的選單 `Picker`，下面接系統的日期列或滾輪。

## 怎麼用

```swift
@State private var due: DateFilter?          // nil 是「關閉」：不看這個日期

Form {
    RelativeDatePicker("歸還日", selection: $due)
}

loans.filter { due?.contains($0.dueDate) ?? true }
```

| 選了 | 下面接著 | 存成 |
|---|---|---|
| 今天 | 沒有 | `.today` |
| 於日期、早於日期、晚於日期 | 一列日期 | `.on`、`.before`、`.after` |
| 指定範圍 | 開始、結束兩列，照 DatePicker「開始和結束」的規則 | `.between` |
| 相對範圍 | 滾輪：未來或過去、多少、天／週／個月／年 | `.next(1, .week)`、`.last(2, .month)`。包含今天，每天跟著今天走 |

- 在「於日期」「早於日期」「晚於日期」「指定範圍」之間換，選好的日期留著（測試：testDateStaysWhenTheComparisonChanges）。再選一次同一種，什麼都不變（測試：testRelativeRange）。
- 按鈕上寫 `due.title()`，例如「過去2個月」。查詢資料庫用 `due.limits()`，找到的跟 `contains` 一樣：不早於 `from`，而且早於 `before`，也就是最後一天的隔天0:00；`nil` 是那一頭沒有限制。測試：testEveryDayAroundAnother。app 自己設了日曆或時區，照 Writing「日期和數字」傳。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `menu`、`before`、`longest` | 只看某一段時間的 | 提醒事項智慧型列表的[日期條件](https://support.apple.com/zh-tw/guide/reminders/remnfec66479/mac)：「今天」、「晚於日期」、「指定範圍」、「相對範圍」 | 整個元件 | 「行事曆」的「結束重複」（一件事重複到哪一天）、「捷徑」 |
| `range` | 只看兩個日期之間的 | 提醒事項的[「指定範圍」](https://support.apple.com/zh-tw/guide/reminders/remnfec66479/mac)：「按一下顯示的日期來輸入開始和結束日期」 | 整個元件；`DatePicker` | 「行事曆」的開始和結束（一件事的時間，`calendar-new`） |
| `relative`、`relative-open` | 寫出是過去或未來的幾天、幾個月 | [提醒事項的「相對範圍」](https://support.apple.com/zh-tw/guide/reminders/remnfec66479/mac) | 相對範圍 | 「行事曆」自訂重複的「每」（多久重複一次） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 一列選單，選了以後，下面多出它需要的列。選單由 `Picker` 排，日期的列照 DatePicker 的規則 | 沒有：「提醒事項」有，沒有公開 | 過濾日期時要用 | 從 iOS 推導：選項和「開始」「結束」照[提醒事項的智慧型列表](https://support.apple.com/zh-tw/guide/reminders/remnfec66479/mac)。那裡沒有：iPhone 的圖，模擬器要登入 iCloud 才打得開。所以排法照「行事曆」的「結束重複」，也是一列選單，選「於日期」以後，下面多一列「結束日期」。選項的名稱是 iOS 自己的字；測試：testWordsOfRelativeDatePicker、testEndOfFilterMovesWithStart、testTheEarlierDayIsTheStart；實測：relativedatepicker-next-row；畫面：`dates-calendar-end-menu`、`dates-calendar-end-date`；位置：跟「行事曆」一樣，多出來的列緊接在選單下面（`dates-calendar-end-date`） |
| 相對範圍 | 一列寫著選好的範圍，值的右邊跟上面那一列差0，點了以後值變成主色，下面打開滾輪，再點一次收起來。滾輪的框疊到那一列的字6.5，選到的那一格高34，有三欄：未來或過去、1到999、哪一種時間 | 有：`UIPickerView`。SwiftUI 的滾輪只有一欄 | 三樣一起才是一段時間，例如「過去2個月」 | 從 iOS 推導：未來或過去、數字、哪一種時間，三樣照提醒事項的「相對範圍」。那裡沒有：iPhone 的樣子，Apple 只寫了 Mac 的三個欄位。所以畫面全部照「行事曆」自訂重複的「每 1天」：那一列、值的顏色、滾輪、1到999（`dates-calendar-custom`、`dates-calendar-custom-every`、`dates-calendar-custom-highest`）。它的滾輪有兩欄，我們多一欄未來或過去。選到的那一格行事曆自己改成高36，我們是 `UIPickerView` 原來的。圖上「月」到卡片右邊23.7，行事曆的「天」21.3，差的是字自己的空白。它下面還有一行小字寫「每天重複一次」，我們沒有，因為值已經寫完整了；測試：testRelativeRange、testAColumnThatStandsLeavesTheOthersAlone；實測：relativedatepicker-range-to-wheel、relativedatepicker-range-value、relativedatepicker-range-colour；位置：跟「行事曆」一樣，滾輪緊接在它的那一列下面（`dates-calendar-custom-every`），也照 [Pickers](https://developer.apple.com/design/human-interface-guidelines/pickers)「A picker works well when displayed in context, below or in proximity to the field people are editing」 |
