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
        .fieldError(about.count > 200 ? "說明太長，請刪掉\(about.count - 200)個字元。" : nil)
} footer: {
    Text("寫會做什麼、要帶什麼。")
}
```

| 要決定的事 | 規則 |
|---|---|
| 高度 | 系統決定：一開始一行，寫多了長高，不設上限。欄位自己不要捲動，讓整張表單捲。「聯絡人」的附註也這樣（`contacts-edit-note`） |
| 名稱 | 表單裡就是欄位的提示字，不另外寫標題，跟「行事曆」新增行程的「附註」一樣（`segments-calendar-new-scrolled`）。頁面上自成一張、已經有字的，用 `Section` 的標題，不然看不出是哪一段；緊接著名稱的說明不用寫，跟「提醒事項」一樣（`reminders-writing`）。同一個名稱也寫進 `.accessibilityLabel`，不然填了字以後旁白只讀內容，見 `TextField.spec.md` 的「不是 iOS 給的」 |
| 說明 | 要寫什麼、寫到什麼程度，放在 footer。Entering data：「Be clear about the data you need」 |
| 字數有上限 | 不算字數給人看，提醒事項和行事曆也不算。超過了才用 `.fieldError` 說要刪掉幾個字元。Entering data：「provide feedback as soon as you detect a problem」 |
| 已經寫好的文字 | 常改的直接寫在頁面上，跟「提醒事項」一樣（`reminders-writing`）；少改的按「編輯」打開整件事的表單，跟「聯絡人」一樣（`contacts-card-below`、`contacts-edit-note`）。Apple 兩種都有，沒有說怎麼分；我們用多常改來分，見 `NavigationBar.spec.md`。怎麼做見 `TextField.spec.md` 的「直接寫在頁面上」 |
| 自己就是一件事的文字 | 一則留言、一篇心得、一封回報才有自己的 `.sheet`，取消用 `.sheetCancelButton(hasChanges:)`。Sheets：「helps people perform a scoped task that’s closely related to their current context」 |

## 不是 iOS 給的

全部是 iOS 給的。

## 參考

- Apple：[Text fields](https://developer.apple.com/design/human-interface-guidelines/text-fields)、[Text views](https://developer.apple.com/design/human-interface-guidelines/text-views)、[Entering data](https://developer.apple.com/design/human-interface-guidelines/entering-data)、[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)
