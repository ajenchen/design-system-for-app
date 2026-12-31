# Notice

這裡有一件事不對勁，處理好之前一直在，下一步是什麼。層級：**原生加固定組法**：iOS 裡做同一件事的是「設定」裡電池的[電池健康度](https://support.apple.com/zh-tw/101575)，元件把那幾列的順序固定下來，每一列都是清單自己的。

還要處理的用 Notice，沒有叉叉；看過就好的用 iOS 的 `TipView`，有叉叉，[TipKit](https://developer.apple.com/documentation/tipkit/highlightingappfeatureswithtipkit)：「A tip dismissed by the user won’t appear again」。

## 何時用

- 會影響這一頁能做什麼的狀態：已達上限、等人核准。[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)：「The current status of something」。
- 頁面自己在背景做的事失敗了，還沒解決：無法同步。[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)：「prefer finding an alternative way to communicate it within the relevant context」。

## 何時不用

| 情況 | 用 | Apple 怎麼說 |
|---|---|---|
| 不回答就做不下去，例如送出失敗 | `Alert.spec.md` | [Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)「An alert gives people critical information they need right away」 |
| 錯在某一欄 | 那一欄下面的文字 | [Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「Show errors right next to the field」 |
| 沒有網路，但有存過的資料 | 見 ContentState 規格的「何時不用」 | — |
| 這裡一筆內容都沒有 | `ContentState` | [ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview)「situations where a view’s content cannot be displayed」 |
| 完成了，例如預約已核准 | 不用 Notice：那一筆的「狀態」寫「已核准」；人不在 app 裡時用通知 | [Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「they only need to know when it doesn’t」 |
| 剛做完，可以還原 | `Undo` | [Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)「Undo and redo gives people easy ways to reverse many types of actions」 |
| 只是要讓人知道，沒有要處理的事，例如休館日；或說明怎麼填 | `Section` 的 `footer` | 「設定」就這樣說明一個開關（`settings-text-size` 的畫面） |
| 看過就好，例如教人用新功能 | `Tip.spec.md`，有叉叉，關掉就不再出現 | [Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)「Tips are a great way to teach people about new or less obvious features」 |

## 怎麼用

```swift
Section {
    Notice("借用上限", state: "已達3件", message: "先歸還一件才能再借。") {
        Button("看借用中的器材") { … }
    }
}
```

- 標題寫哪一件事，`state` 寫它現在怎樣，跟「電池健康度」後面寫「尚未驗證」一樣。一句話就說得完的，只寫標題，跟「重要電池訊息」一樣（[電池健康度](https://support.apple.com/zh-tw/101575)）。
- 放在它說的東西旁邊，[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)：「near the items it describes」。自己一個 `Section`；跟整頁有關的放在最上面，跟「電池健康度」一樣，在那一頁的第一區（[電池健康度](https://support.apple.com/zh-tw/101575)；離多遠由 `Section` 排）。
- 沒有圖示，也沒有顏色，哪裡不對用字說：「重要電池訊息」就只有字（[電池健康度](https://support.apple.com/zh-tw/101575)）。「郵件」說有過濾的那一行有圖示（[使用手冊](https://support.apple.com/zh-tw/guide/iphone/iph057d5e515/ios)），但是那是隨時可以關掉的，不是出了問題。
- 動作寫原生的 `Button`，不加樣式，一顆就是一列。
- 背景做的事失敗就給 `retry`，元件會放「再試一次」，按下去會轉圈，見 `ContentState.spec.md`。
- 頁面開著之後才加上去的，加的那一行程式也要告訴旁白：`AccessibilityNotification.Announcement("無法同步借用紀錄").post()`，[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)：「Inform VoiceOver when visible content or layout changes occur」。
- 只放在 `List` 或 `Form` 裡：列、線、底色和圓角都是清單的。頁面不是清單時，把這幾列放進一個 `List`，不另外做一張卡片。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `limit`、`kinds`、`longest` | 知道有一件事不對勁、下一步做什麼，處理好之前一直在 | [「設定」的「電池健康度」](https://support.apple.com/zh-tw/101575) | 這個元件本身；標題；現況；說明；動作 | 提醒事項的 iCloud 那一塊（可以不理的建議）、「照片」的 iCloud 狀態、「郵件」 |

## 從 iOS 拿的

有哪些東西、順序、粗細和顏色照「設定」的[「電池健康度」](https://support.apple.com/zh-tw/101575)，大小和距離照 iOS 27 的清單：

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 標題 | 第一行、粗體：[電池健康度](https://support.apple.com/zh-tw/101575)。大小和距離：清單的列（`values-settings-language`、`segments-screen-time`）。那裡沒有：圖是 iOS 18 的，量不到 iOS 27 的大小，模擬器也沒有電池；實測：notice-title-left、notice-title-top、notice-title-height | `headline`，離左邊 20，離上緣 15，一行高 20 |
| 現況 | 灰色、在標題那一行的最後面：[電池健康度](https://support.apple.com/zh-tw/101575)。大小和距離：清單的列（`text-lists-calendar-left`）。那裡沒有：圖是 iOS 18 的，量不到 iOS 27 的大小，模擬器也沒有電池；實測：notice-state-right、notice-state-line、notice-state-height、notice-state-colour | 灰色，在標題那一行的最後面，離右邊 20，上下的中間差 0；放不下時換到標題下面，跟清單的 `LabeledContent` 一樣 |
| 說明 | 黑色、比標題小、在標題下面：[電池健康度](https://support.apple.com/zh-tw/101575)。大小和距離：清單的列（`segments-screen-time`）。那裡沒有：圖是 iOS 18 的，量不到 iOS 27 的大小，模擬器也沒有電池；實測：notice-title-message、notice-message-height、notice-message-bottom | `subheadline`，黑色，一行高 18，在標題下面 4，離下緣 15 |
| 動作 | 主色的字、自己一列：[電池健康度](https://support.apple.com/zh-tw/101575)。大小和距離：清單的一列（「加入附件⋯」`calendar-new`、「加入語言⋯」`values-settings-language`）。那裡沒有：圖是 iOS 18 的，量不到 iOS 27 的大小，模擬器也沒有電池；實測：notice-action-height、notice-action-left、notice-action-top、notice-action-bottom | 主色的字，畫出來的筆畫離左邊 20.7，離線 18.7，離下緣 18，整列都按得到，高 52 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 這個元件本身 | 把「電池健康度」那幾列的順序固定下來 | 有：「設定」自己排的，沒有給 app 用的零件 | 每一頁說同一種事都長得一樣 | 從 iOS 推導：[電池健康度](https://support.apple.com/zh-tw/101575)；實測：notice-title-top、notice-title-message、notice-action-height；位置：跟「電池健康度」一樣，標題、說明，再下面一列是動作（[電池健康度](https://support.apple.com/zh-tw/101575)） |

## 參考

- Apple：[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)（只是告知就不要用警告，改在內容旁邊說）、[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)（狀態放在它說的東西旁邊）、[電池健康度](https://support.apple.com/zh-tw/101575)（同一件事在 iOS 裡的樣子）
