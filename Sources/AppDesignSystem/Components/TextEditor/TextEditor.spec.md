# TextEditor

輸入好幾行的文字。層級：**原生**。表單裡用 `axis: .vertical` 的 [TextField](https://developer.apple.com/documentation/swiftui/textfield/init(_:text:prompt:axis:))：它有提示字，會跟著字長高。整頁都是文字時用 [TextEditor](https://developer.apple.com/documentation/swiftui/texteditor)：「A view that can display and edit long-form text」，要格式就用 `RichTextEditor`。

## 何時用

- 說明、備註、心得這類沒辦法事先知道長度的文字。Text fields：「To let people input larger amounts of text, use a text view instead」

## 何時不用

- 只有一行 → TextField。Text views：「If you need to display a small amount of text, it’s simpler to use a label or — if the text is editable — a text field」

## 怎麼用

```swift
Section {
    TextField("說明", text: $about, axis: .vertical)
        .accessibilityLabel("說明")
        .staysInSight()
        .fieldError(about.count > 200 ? "說明太長，請刪掉\(about.count - 200)個字元。" : nil)
} footer: {
    Text("寫會做什麼、要帶什麼。")
}
```

| 要決定的事 | 規則 |
|---|---|
| 高度 | 系統決定：一開始一行，寫多了長高，不設上限。欄位自己不要捲動，讓整張表單捲。「聯絡人」的附註也這樣（`contacts-edit-note`）。每一個都加 `.staysInSight()`，寫長了表單才會跟著捲 |
| 名稱 | 表單裡就是欄位的提示字，不另外寫標題，跟「行事曆」新增行程的「附註」一樣（`segments-calendar-new-scrolled`）。頁面上自成一張、已經有字的，用 `Section` 的標題，不然看不出是哪一段；緊接著名稱的說明不用寫，跟「提醒事項」一樣（`reminders-writing`）。同一個名稱也寫進 `.accessibilityLabel`，不然填了字以後旁白只讀內容，見 `TextField.spec.md` 的「不是 iOS 給的」 |
| 說明 | 要寫什麼、寫到什麼程度，放在 footer。Entering data：「Be clear about the data you need」 |
| 字數有上限 | 不算字數給人看，提醒事項和行事曆也不算。超過了才用 `.fieldError` 說要刪掉幾個字元。Entering data：「provide feedback as soon as you detect a problem」 |
| 已經寫好的文字 | 常改的直接寫在頁面上，跟「提醒事項」一樣（`reminders-writing`）；少改的按「編輯」打開整件事的表單，跟「聯絡人」一樣（`contacts-card-below`、`contacts-edit-note`）。Apple 兩種都有，沒有說怎麼分；我們用多常改來分，見 `NavigationBar.spec.md`。怎麼做見 `TextField.spec.md` 的「直接寫在頁面上」 |
| 自己就是一件事的文字 | 一則留言、一篇心得、一封回報才有自己的 `.sheet`，取消用 `.sheetCancelButton(hasChanges:)`。Sheets：「helps people perform a scoped task that’s closely related to their current context」 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `in-form` | 在表單裡寫一段很長的字 | 「聯絡人」的附註（`contacts-edit-note`） | 跟著正在寫的那一行 | 「行事曆」新增行程的「附註」、「提醒事項」的附註 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 跟著正在寫的那一行 | `.staysInSight()`：欄位長高、鍵盤打開或轉動手機，表單自己捲到看得到整個欄位；放不下就看得到正在寫的那一行。留言的輸入欄也用這個 | 沒有：放進 `List` 或 `Form` 的 `TextField` 不會，字長到鍵盤後面就看不到。「聯絡人」的附註會捲 | 寫下去的字不能在鍵盤後面。做法靠 `List` 的列是 `UICollectionViewCell`、`TextField(axis: .vertical)` 裡面是 `UITextView`，Apple 沒有寫明；哪天不是了，只會不再自己捲，要用手捲，字還在 | 從 iOS 推導：「聯絡人」的附註（`contacts-edit-note`）；測試：testLongTextStaysAboveTheKeyboard；位置：不放東西 |
| 變寬以後的高度 | 欄位變寬就重算要幾行：`.staysInSight()` 和 `NameField` 都會 | 沒有：iPhone Duo 打開再摺起來，`TextField(axis: .vertical)` 留著比較窄時的行數，一行字的列從 28 變成 56 高 | 字下面不該空一行。做法靠行數的上限變了 iOS 就重算，Apple 沒有寫明；哪天不是了，只會多空幾行 | 從 iOS 推導：第一次打開時，同樣寬的欄位只有字的高度；測試：testNameCountsItsLinesAnew；位置：不放東西 |

## 參考

- Apple：[Text fields](https://developer.apple.com/design/human-interface-guidelines/text-fields)、[Text views](https://developer.apple.com/design/human-interface-guidelines/text-views)、[Entering data](https://developer.apple.com/design/human-interface-guidelines/entering-data)、[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)
