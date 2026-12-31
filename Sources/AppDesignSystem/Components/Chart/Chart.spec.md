# Chart

用圖比較數量、看變化。層級：**原生**，直接用 [Swift Charts](https://developer.apple.com/documentation/charts)。顏色也是它的。

## 先問：需不需要圖

[要讓人看出什麼時才畫圖](https://developer.apple.com/design/human-interface-guidelines/charting-data)。只是把資料列出來，用 `List` 或 `Table`，可以捲動、搜尋和排序。

Apple 的 [Charts](https://developer.apple.com/design/human-interface-guidelines/charts)：

| 想看什麼 | 用什麼 |
|---|---|
| 不同的東西比大小，或每天、每月的總數 | `BarMark` |
| 整體裡的組成 | 疊起來的 `BarMark` |
| 一段時間的變化 | `LineMark` |

## 怎麼用

```swift
Section("借出的器材") {
    Text("\(Text("408").font(.largeTitle))\(Text("件").font(.body).foregroundStyle(Color(.secondaryLabel)))")
        .fontWeight(.medium)
    Text("最近7天").font(.subheadline.weight(.medium)).foregroundStyle(Color(.secondaryLabel))
    Chart(days) { day in
        BarMark(x: .value("日期", day.date, unit: .day), y: .value("借出", day.count))
            .accessibilityLabel(day.name)
            .accessibilityValue("\(day.count)件")
    }
    .chartXAxis { AxisMarks(format: .dateTime.day()) }   // 寫短的，不然字最大時變成「3…」
    .chartXSelection(value: $selection)
    .frame(height: 290)
}

LineMark(…)
    .foregroundStyle(by: .value("地點", place))
    .symbol(by: .value("地點", place))

Chart(places) { BarMark(x: .value("借出", $0.count), y: .value("地點", $0.name)) }   // 名稱長：橫的長條
    .chartYAxis { AxisMarks(position: .leading) }                                   // 名稱在長條前面
```

## 規則

- 顏色和圖例由 Swift Charts 給，不指定，小圖例外。[不能只靠顏色分](https://developer.apple.com/design/human-interface-guidelines/charts)，所以折線加上 `.symbol(by:)`。
- 同一份資料在每張圖都用[同一種圖和同樣的顏色](https://developer.apple.com/design/human-interface-guidelines/charting-data)。產品的分類已經有自己的顏色（`Hue`）時，也用那一個。
- 標題寫量的是什麼。看得出結論時，[在下面用一句話寫出來](https://developer.apple.com/design/human-interface-guidelines/charting-data)。
- 圖的上面先寫數字，數字下面寫是哪段時間，都跟「健康」一樣（`segments-health-steps`）：數字 `largeTitle`，單位小而灰，時間是灰色的 `subheadline`，字都是 `medium`。實測：chart-number、chart-period-size、chart-period-colour、chart-period。
- 只看一眼的[小圖](https://developer.apple.com/design/human-interface-guidelines/charting-data)也照「[健康](https://support.apple.com/zh-tw/guide/iphone/iphe3d379c32/ios)」，釘選的卡片：數字 `title` 在前，圖在後，寬78、高52，數字和長條站在同一條線上；長條是 `systemGray5`，只有最後一條有顏色；沒有軸。模擬器量不到：數字是從 Apple 的圖量的，模擬器的「健康」沒有資料。
- 手指在圖上移動時，用 `.chartXSelection` 在那一點加一條 `RuleMark`，並寫出那一點的數字。Apple 的「股市」就是[拖一條直線看那個時間的數字](https://developer.apple.com/design/human-interface-guidelines/charts)。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 要讀數字的圖 | 高290，跟「健康」的步數圖一樣（`system-screens-segments`）。長條旁邊有名稱的，用 `@ScaledMetric` 跟著字變高 | 有：100，不管多寬。字最大時也是 | 刻度的數字疊在一起，讀不到 | iOS 壞掉：iosfaults-chart-height |

## 無障礙

- 每個點都要有[名稱和數值](https://developer.apple.com/design/human-interface-guidelines/charts)，日期寫全名，不寫「一」「二」。

## 參考

- Apple：[Charts](https://developer.apple.com/design/human-interface-guidelines/charts)、[Charting data](https://developer.apple.com/design/human-interface-guidelines/charting-data)、[Swift Charts](https://developer.apple.com/documentation/charts)
