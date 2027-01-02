# Stepper

把一個小數字加一或減一。層級：**原生**，直接用系統的 `Stepper`。

- 適合按幾下就到得了的數字（[Apple](https://developer.apple.com/design/human-interface-guidelines/steppers)：「Steppers work well by themselves for making small changes that require a few taps or clicks.」）。

## 怎麼用

名稱就是一句包含數字的話，因為加減鈕自己不顯示數字（[Apple](https://developer.apple.com/design/human-interface-guidelines/steppers)：「make sure people know which value they’re changing」）。

```swift
Stepper("借\(days)天", value: $days, in: 1...14)
```

數字可能差很多時，名稱的位置放一個輸入欄位（[Apple](https://developer.apple.com/design/human-interface-guidelines/steppers)：「Consider pairing a stepper with a text field when large value changes are likely.」）。

```swift
Stepper(value: $copies, in: 1...500) {
    // 輸入欄位可以是空的，要 Int?；加減鈕要 Int
    NumberFieldRow("傳單", value: Binding($copies), in: 1...500, unit: "張")
}
```

到了最多或最少，iOS 自己把那一邊停用；為什麼只能到這裡，寫在 `Section` 的 `footer`：「教室最多坐30人。」（[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「Show people when a command can’t be carried out and help them understand why」）。

數字現在不能改時，用 `LabeledContent` 顯示，不要整列停用。iOS 的加減鈕停用以後，名稱和「＋」還是全黑，看起來還能按（iOS 27 的模擬器看過）。只能看的值，照「設定」的「機型名稱」（模擬器的畫面：`settings-about`）。

## 不是 iOS 給的

全部是 iOS 給的。
