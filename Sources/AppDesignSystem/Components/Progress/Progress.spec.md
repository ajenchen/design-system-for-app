# Progress

正在進行的事，以及還要多久。層級：**原生**，直接用 `ProgressView` 和 `.redacted`。整個畫面在等已經包在 `ContentState` 的 `.loading` 裡。

## 選哪一種

先看算不算得出還要多久。算得出就讓人看到做到哪裡：一頁或一列用長條，一張照片用圓環。[Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)：「When possible, use a determinate progress indicator」。

| 情況 | 用 | Apple 怎麼說 |
|---|---|---|
| 算得出，在一頁或一列裡 | 長條：`ProgressView(value:total:)` | 「A determinate progress indicator shows the progress of a task by filling a linear or circular track」 |
| 算得出，是一張照片的 | 圓環：`Gauge` 加 `.gaugeStyle(.accessoryCircularCapacity)`，見 `Attachment.spec.md` | 同一句。`ProgressView` 的 `.circular` 在 iPhone 上不管數字，只會轉（`progress-round-ios`），[CircularProgressViewStyle](https://developer.apple.com/documentation/swiftui/circularprogressviewstyle)：「On watchOS, and in widgets and complications, a circular progress view appears as a gauge with the accessoryCircularCapacity style」，所以直接用那一個 |
| 按鈕按下去正在做 | `Button("送出中⋯", isWorking: true)`，見 `Button.spec.md` | [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「Configure a button to display an activity indicator when you need to provide feedback about an action that doesn’t instantly complete」 |
| 正在載入一份清單，知道是哪一種列 | 同樣的列加 `.redacted(reason: .placeholder)` | [Loading](https://developer.apple.com/design/human-interface-guidelines/loading)「consider showing placeholder text, graphics, or animations as content loads」 |
| 正在載入，不知道會有什麼 | 整頁用 `.contentState(.loading("正在載入器材"))`，一區用 `ContentStateRow(.loading(…))` | [Loading](https://developer.apple.com/design/human-interface-guidelines/loading)「use an indeterminate progress indicator when you don’t」 |
| 已經有內容，要更新 | `.refreshable` | 「A refresh control lets people immediately reload content」 |

額度、分數這種不會跑的數字不是進度，見 `Gauge.spec.md`。[Gauge](https://developer.apple.com/documentation/swiftui/gauge)：「a current level of a value in relation to a specified finite capacity」。

## 等的時候

- 馬上顯示：轉圈，或灰色的列。不先等一下，也不留白。Loading：「Show something as soon as possible」
- 用轉圈還是長條，開始時就決定，中途不從轉圈換成長條。Progress indicators：「Don’t switch from the circular style to the bar style」
- 看不出在等什麼時，加一句字說在做什麼，不寫「載入中」「請稍候」。Progress indicators：「Avoid vague terms like loading or authenticating」
- 能停下來就給取消。Progress indicators：「When it’s feasible, let people halt processing」。按鈕自己一列，不寫進 `ProgressView` 的標題：iOS 把標題、進度和按鈕讀成一樣東西，旁白就找不到那顆按鈕；測試：testStoppingALongJob
- 停了就說停了，不要讓轉圈一直轉：換成 `Notice` 或 `ContentState`。Progress indicators：「If a process stalls for some reason, provide feedback that helps people understand the problem」
- 做完就拿掉，不留一條滿的。Progress indicators：「disappearing after it completes」
- 離開 app 也要做完的：用 iOS 26 的 `BGContinuedProcessingTask`，進度由系統顯示，見[背景繼續執行](https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados)。

## 怎麼用

```swift
Button(isSending ? "送出中⋯" : "送出", isWorking: isSending) { send() }

ProgressView(value: 32, total: 50) {
    Text("正在匯入器材清單")
} currentValueLabel: {
    Text("50件裡的第32件")
}

List(anyItems) { EquipmentRow(item: $0) }
    .redacted(reason: .placeholder)
```

- 只有轉圈、沒有文字時，加 `.accessibilityLabel`，[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)：「Provide alternative labels for all key interface elements」。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 灰色的列給旁白的字 | 整份清單一句，用 `.accessibilityRepresentation { ProgressView("正在載入器材") }` | 沒有 | 還沒載入的字讀出來是錯的 | Apple 規範：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Be sure to keep your descriptions up-to-date as your app’s interface and content change」；測試：testRowsThatAreNotThereYet |

## 參考

- Apple：[Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)、[Loading](https://developer.apple.com/design/human-interface-guidelines/loading)、[背景繼續執行](https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados)
