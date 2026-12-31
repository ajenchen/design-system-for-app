# Slider

在一段範圍裡憑感覺調整。層級：**原生**，直接用系統的 `Slider`。

- 要看到或打出確切的數字 → [配一個輸入欄位和 `Stepper`](https://developer.apple.com/design/human-interface-guidelines/sliders)（Apple：「people may appreciate seeing the exact slider value」）。
- 音量 → 系統的音量元件（[Apple](https://developer.apple.com/design/human-interface-guidelines/sliders)：「Don’t use a slider to adjust audio volume.」）。

## 怎麼用

名稱寫在區段的標題，兩端各一個圖示（[Sliders](https://developer.apple.com/design/human-interface-guidelines/sliders)「A slider can optionally display left and right icons that illustrate the meaning of the minimum and maximum values」）。「設定」的「放大文字」也是這樣：滑桿自己一列，兩端是小的和大的「大」，旁邊沒有值（`sliders-larger-text`）。

```swift
Section("補光燈亮度") {
    Slider(value: $light) {
        Text("補光燈亮度")                    // 畫面上不出現，旁白讀它
    } minimumValueLabel: {
        Image(systemName: "sun.min").accessibilityHidden(true)
    } maximumValueLabel: {
        Image(systemName: "sun.max").accessibilityHidden(true)
    }
}
```

| 情況 | 寫法 |
|---|---|
| 兩端 | 小的在左邊，大的在右邊（[Apple](https://developer.apple.com/design/human-interface-guidelines/sliders)：「minimum values on the leading side and maximum values on the trailing side」） |
| 停在固定的格子 | [`step:`](https://developer.apple.com/documentation/updates/swiftui)，系統自動畫刻度 |
| 有一個標準值 | [`neutralValue:`](https://developer.apple.com/documentation/swiftui/slider)，從標準值往兩邊填色 |
| 百分比聽不懂 | [`.accessibilityValue("偏暖")`](https://developer.apple.com/documentation/uikit/uiaccessibilityelement/accessibilityvalue)，旁白改讀這個字 |
| `enabledBounds:` | 現在不要用：畫面一出現 app 就當掉（iosfaults-slider-bounds，測試：testSliderWithBounds） |

## 不是 iOS 給的

全部是 iOS 給的。
