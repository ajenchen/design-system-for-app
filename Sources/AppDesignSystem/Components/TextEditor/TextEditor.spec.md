# TextEditor

輸入好幾行的文字。層級：**原生**。表單裡用 `axis: .vertical` 的 [TextField](https://developer.apple.com/documentation/swiftui/textfield/init(_:text:prompt:axis:))：它有提示字，會跟著字長高；面板裡只有這一格也用它（`sheet`）。像「備忘錄」那樣整頁都是文字，用 [TextEditor](https://developer.apple.com/documentation/swiftui/texteditor)：「A view that can display and edit long-form text」，要格式就用 `RichTextEditor`。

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
| 名稱 | 表單裡就是欄位的提示字，不另外寫標題，跟「行事曆」新增行程的「附註」一樣（`values-calendar-empty-2`）。頁面上自成一張、已經有字的，用 `Section` 的標題，不然看不出是哪一段；說明就在那件東西的名稱下面時不用標題，跟「提醒事項」一樣（`reminders-writing`）。同一個名稱也寫進 `.accessibilityLabel`，見 `TextField.spec.md` 的「不是 iOS 給的」 |
| 字數有上限 | 不算字數給人看，提醒事項和行事曆也不算。超過了才用 `.fieldError` 說要刪掉幾個字元。Entering data：「provide feedback as soon as you detect a problem」 |
| 已經寫好的文字 | 見 `NavigationBar.spec.md` |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `in-form` | 在表單裡寫一段很長的字 | 「聯絡人」的附註（`contacts-edit-note`） | 跟著正在寫的那一行 | 「行事曆」新增行程的「附註」、「提醒事項」的附註 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 跟著正在寫的那一行 | `.staysInSight()`：欄位長高、鍵盤打開或轉動手機，表單自己捲到看得到整個欄位；放不下就看得到正在寫的那一行。`NameField` 和留言的輸入欄也用這個；`RichTextEditor` 自己會 | 沒有：放進 `List` 或 `Form` 的 `TextField` 和 `UITextView` 不會，字長到鍵盤後面就看不到。「聯絡人」的附註會捲 | 寫下去的字不能在鍵盤後面。做法靠 `List` 的列是 `UICollectionViewCell`、`TextField(axis: .vertical)` 裡面是 `UITextView`，Apple 沒有寫明；哪天不是了，只會不再自己捲，要用手捲，字還在 | 從 iOS 推導：「聯絡人」的附註（`contacts-edit-note`）；測試：testLongTextStaysAboveTheKeyboard、testNameIsWrittenInPlace、testPageStaysWhereSomebodyWrites、testChangedCommentIsNotCoveredWhenThePhoneTurns；位置：不放東西 |
| 變寬以後的高度 | 欄位變寬，鍵盤也停下來以後重算要幾行，也是 `.staysInSight()` 做的 | 沒有：iPhone Duo 打開再摺起來，`TextField(axis: .vertical)` 留著比較窄時的行數，一行字的列從 28 變成 56 高；手機轉成橫的也一樣 | 字下面不該空一行。做法靠行數的上限變了 iOS 就重算（畫面還在換、或鍵盤還沒停的時候算，正在寫的欄位留著原來的行數，所以停下來以後再算一次），再由欄位自己說要多高（[fixedSize](https://developer.apple.com/documentation/swiftui/view/fixedsize(horizontal:vertical:))），不然清單的列留著原來的高度；Apple 沒有寫明；哪天不是了，只會多空幾行 | 從 iOS 推導：第一次打開時，同樣寬的欄位只有字的高度；測試：testFieldsCountTheirLinesAnew、testChangedCommentIsNotCoveredWhenThePhoneTurns；位置：不放東西 |

## 參考

- Apple：[Entering data](https://developer.apple.com/design/human-interface-guidelines/entering-data)
