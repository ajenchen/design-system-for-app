# Alert

停下來等人回答的系統對話框。層級：**原生**，直接用 `.alert` 和 `.confirmationDialog`。

## 選哪一種

| 情況 | 用 | 例 | 依據 |
|---|---|---|---|
| 可以還原：再按一次就回得去，或那一頁有 `.undoButton` 收得回來 | 都不用，直接做，見 `Undo.spec.md` | 從喜好項目中移除 | Alerts：「Avoid displaying alerts for common, undoable actions, even when they’re destructive」 |
| 人按了按鈕，而且救不回來，或要選怎麼做 | `.confirmationDialog`，掛在那顆按鈕上；從一列的選單或滑動選的，掛在那一列上 | 取消預約；從「⋯」刪除一則留言 | Action sheets：「Use an action sheet — not an alert — to offer choices related to an intentional action」；Alerts：「In comparison, when people take an uncommon destructive action that they can’t undo, it’s important to display an alert in case they initiated the action accidentally.」；模擬器的畫面：`contacts-delete` |
| 同一件事，但是從標題列的「更多」選的 | `.alert`，有「取消」和那個動作 | 從「更多」刪除預約 | 上一列 Alerts 的那一句，「提醒事項」從「更多」選「刪除列表」也是（`deleting-reminders-question`）：選單收起來了，沒有東西可以指，問句在畫面中間。[Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons) 說的是另一種：「When people choose a destructive action, the system displays an action sheet (iOS) or popover (iPadOS) in which they can confirm their choice or cancel the action」，不照它，因為 Apple 自己的 app 在這裡用警告 |
| App 主動說的事，不處理就做不下去 | `.alert` | 器材剛剛被借走 | Action sheets：「an alert is usually unexpected, generally telling people about a problem or a change in the current situation that might require them to act」 |
| 人按下去，沒做成 | 那個東西在畫面上：寫在它旁邊，留言寫「尚未送達」，檔案寫原因，填錯的那一欄用 `.fieldError`。沒有地方可以寫，例如整張表單沒送出去：`.alert`，有「再試一次」和「取消」，填的都留著 | 無法送出預約 | Feedback：「Show people when a command can’t be carried out and help them understand why」；旁邊：Writing：「display it as close to the problem as possible」；警告：Action sheets：「an alert is usually unexpected, generally telling people about a problem」 |
| App 要人填一個字才做得下去 | `.alert` 加 `SecureField` 或 `TextField` | 打開有密碼的合約 | Alerts：「If supported, include a text field only if you need people’s input to resolve the situation. For example, you might need to present a secure text field to receive a password.」 |
| 人要做一件事，得填資料 | 見 `Sheet.spec.md` | 新增工作坊 | Sheets：「A sheet is useful for requesting specific information from people or presenting a simple task that they can complete before returning to the parent view.」 |
| 只是告知，也就是只有「好」可以按 | 寫在它說的東西旁邊：要人處理的用 `Notice`，不用的用 `Section` 的 `footer`，其他見 Notice 規格的「何時不用」 | 掃到別的倉庫的箱子；休館日 | Alerts：「Avoid using an alert merely to provide information」 |
| App 剛打開 | 不跳對話框 | 沒有網路 | Alerts：「Avoid showing an alert when your app starts」 |

## 怎麼用

```swift
Button("取消預約", role: .destructive) { asks = true }
    .confirmationDialog("要取消這筆預約嗎？", isPresented: $asks, titleVisibility: .visible) {
        Button("取消預約", role: .destructive) { … }
    }

.alert("三腳架剛剛被借走了", isPresented: $isGone) {
    Button("看其他三腳架") { … }
    Button("取消", role: .cancel) {}
} message: {
    Text("你填的資料還在，換一件就能送出。")
}
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 掛在哪裡 | 確認對話框掛在按下去的那顆按鈕上，會從它長出來；掛在整頁上，箭頭會指到不相干的東西。按鈕自己一列時，字要跟那一列一樣寬，對話框才在那一列的中間，不蓋住字 | Adopting Liquid Glass：「Position an action sheet’s anchor next to the control it originates from」；模擬器的畫面：`contacts-delete`；實測：alert-confirm-middle |
| 問句 | 確認對話框要寫 `titleVisibility: .visible`，不寫就看不到問句 | 模擬器的畫面：`contacts-delete`、`calendar-new-discard`；沒寫的樣子：`iosfaults-swipe-question-list` |
| 取消 | 確認對話框不用寫，iOS 有；警告要寫 | confirmationDialog：「Dialogs include a standard dismiss action by default」；Alerts：「If there’s a destructive action, include a Cancel button」 |
| 會刪東西的按鈕 | `role: .destructive`，順序交給系統 | Action sheets：「Use the destructive style for buttons that perform destructive actions」；confirmationDialog：「The system may reorder the buttons based on their role and prominence」 |
| 幾顆按鈕 | 警告最多三顆；確認對話框不要多到要捲動 | Alerts：「alerts display a title, optional informative text, and up to three buttons」；Action sheets：「Avoid letting an action sheet scroll.」 |

## 怎麼寫

| 地方 | 規則 | 要 | 不要 | 依據 |
|---|---|---|---|---|
| 問句 | 「要」或「確定要」，加動詞和東西，加「嗎？」 | 要刪除「木工入門」嗎？ | 確定嗎？ | 模擬器的畫面：`calendar-new-discard`「確定要捨棄新的行程嗎？」、`contacts-delete`「確定要刪除此聯絡人嗎？」 |
| 標題：出事 | 說發生了什麼，不超過兩行 | 三腳架剛剛被借走了 | 錯誤、操作失敗 | Alerts：「describe what happened, the context in which it happened, and why」 |
| 說明 | 標題沒說的後果才寫，寫完整的句子 | 此動作無法還原。 | 請確認是否刪除 | Alerts：「Include informative text only if it adds value」 |
| 按鈕 | 一兩個詞的動詞，看按鈕就知道會怎樣 | 刪除、取消預約 | 是、否、確定 | Alerts：「Aim for a one- or two-word title that describes the result of selecting the button」 |
| 不做的按鈕 | 一律「取消」 | 取消 | 我再想想 | Alerts：「Always use “Cancel” to title a button that cancels the alert’s action」 |
| 只有一顆按鈕 | 「好」 | 好 | 我知道了 | Alerts：「In informational alerts only, you can use “OK” for acceptance」 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `confirm` | 按了救不回來的那一顆，再確定一次 | 「聯絡人」的「刪除聯絡人」（`contacts-delete`） | 確認對話框在哪裡 | — |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 確認對話框在哪裡 | 「聯絡人」的「刪除聯絡人」；實測：alert-confirm-middle | 左右在按下去的那一列的中間，在它的上面 |

## 不是 iOS 給的

全部是 iOS 給的。

## 參考

- Apple：[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)、[Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets)、[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)、[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)、[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)、[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)、[confirmationDialog](https://developer.apple.com/documentation/swiftui/view/confirmationdialog(_:ispresented:titlevisibility:actions:message:))
