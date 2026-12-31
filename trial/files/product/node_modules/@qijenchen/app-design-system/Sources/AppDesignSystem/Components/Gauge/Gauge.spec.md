# Gauge

一個數字在範圍裡的哪裡：離目標多遠、離上限多近。層級：**原生**，直接用 [`Gauge`](https://developer.apple.com/documentation/swiftui/gauge)。

## 選哪一種

| 情況 | 用 |
|---|---|
| 有目標或上限的數字 | [`Gauge`](https://developer.apple.com/design/human-interface-guidelines/gauges) |
| 沒有範圍的數字 | [`LabeledContent`](https://developer.apple.com/documentation/swiftui/labeledcontent) |
| 事情做到哪裡了 | [`ProgressView`](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) |
| 要讓人調整 | [`Slider`](https://developer.apple.com/design/human-interface-guidelines/sliders) |

## 怎麼用

```swift
Gauge(value: 184, in: 0...240) {
    Text("春季班報名")
} currentValueLabel: {
    Text("184人")
} minimumValueLabel: {
    Text("0")
} maximumValueLabel: {
    Text("240")
}
```

## 規則

- 寫出名稱、目前的數字和兩端（[Gauges](https://developer.apple.com/design/human-interface-guidelines/gauges)）。
- 兩端[寫短的](https://developer.apple.com/design/human-interface-guidelines/gauges)：`.number.notation(.compactName)` 把 20,000 寫成「2萬」。長的數字在字最大時會斷成兩行。
- 不寫樣式，用 iOS 自己選的長條。`accessory` 開頭的小圓形和小長條是[給鎖定畫面的](https://developer.apple.com/design/human-interface-guidelines/gauges)。
- 平常不指定顏色。快到上限用 `ColorToken.warning`，超過用 `ColorToken.error`，而且[寫出來，不只換顏色](https://developer.apple.com/design/human-interface-guidelines/color)。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 快到上限、超過的顏色 | `ColorToken.warning`、`ColorToken.error` | 沒有。顏色由 app 給 | 跟別處的警告和錯誤同一個顏色 | 使用者：狀態色 |

## 無障礙

- 名稱和目前的數字都要給，[旁白才讀得到](https://developer.apple.com/design/human-interface-guidelines/voiceover)。

## 參考

- Apple：[Gauges](https://developer.apple.com/design/human-interface-guidelines/gauges)、[Gauge](https://developer.apple.com/documentation/swiftui/gauge)
