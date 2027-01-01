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
    // 寫短的，不然字最大時變成「3…」；四天寫一個，不然最後一天的字疊到另一條軸的0
    .chartXAxis { AxisMarks(format: .dateTime.day(), values: .stride(by: .day, count: isLargeText ? 4 : 2)) }
    .chartXSelection(value: $selection)
    .frame(height: 290)
}

Text((first..<last).formatted(.interval.year().month()))      // 「2026年9月至2027年2月」，軸上就不用寫哪一年
Chart(months) { month in                                       // 一個月一個月的折線
    LineMark(x: .value("月", month.date, unit: .month), y: .value("人次", month.count))
        .foregroundStyle(by: .value("地點", month.place))
        .symbol(by: .value("地點", month.place))
}
.chartXAxis { AxisMarks(format: .dateTime.month(), values: .stride(by: .month, count: isLargeText ? 3 : 2)) }
.frame(height: 250 + below)                                    // @ScaledMetric(relativeTo: .caption2) var below = 40

Chart(parts) { part in                                         // 疊起來的長條
    BarMark(x: .value("月", part.month, unit: .month), y: .value("借出", part.count))
        .foregroundStyle(by: .value("主題", part.topic))
        .offset(x: 0, yStart: 0, yEnd: 1)                         // 縫
    PointMark(x: .value("月", part.month, unit: .month), y: .value("借出", part.below + part.count / 2))
        .symbol(by: .value("主題", part.topic))                    // 段裡和圖例的形狀
        .foregroundStyle(.black)
}
.chartSymbolScale(domain: topics.map(\.name), range: topics.map(\.shape))
.chartXAxis { … }                                              // 月份和高度跟上面的折線一樣，一個月或兩個月寫一個

Chart(places) { place in                                       // 名稱長：橫的長條
    BarMark(x: .value("借出", place.count), y: .value("地點", place.name), height: .ratio(0.4))
        .annotation(position: .top, alignment: .leading) { Text(place.name) … }   // 名稱在長條上面
}
.chartYAxis(.hidden)
.padding(.top, above)                                          // @ScaledMetric(relativeTo: .caption2) var above = 5
```

## 規則

- 顏色和圖例由 Swift Charts 給，不指定，小圖例外。[不能只靠顏色分](https://developer.apple.com/design/human-interface-guidelines/charts)，所以折線加上 `.symbol(by:)`。
- 橫的長條，名稱寫在自己那一條的上面，`caption2`、灰色，跟 iOS 的刻度一樣：[Charts](https://developer.apple.com/design/human-interface-guidelines/charts)「placing a longer axis label, such as a category name, inside the plot area when doing so doesn’t obscure important information.」長條只佔四成（`height: .ratio(0.4)`），名稱放得進兩條中間，離自己那一條比較近。不用軸來寫：iOS 27 放在兩條中間的格線上，會被上面那一條蓋住。
- 疊起來的長條，段和段中間空一條縫，每一段裡再放一個 `PointMark`，圖例就有同樣的形狀；`BarMark` 加 `.symbol(by:)`，圖例還是圓點。[Charts](https://developer.apple.com/design/human-interface-guidelines/charts)：「in a bar chart that stacks marks in a single row or column, it’s common to assign a different color to each mark. In this design, adding separators between the marks can help people distinguish individual ones.」「One way to supplement color is to use different shapes or patterns to depict different parts of data.」縫寬1，是在那一頁的圖上量的，iPhone 的儲存空間：卡片寬492點陣是370，縫1點陣多一點。形狀的大小是 iOS 給點的；黑色：[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)「it’s important that there’s enough contrast between foreground text and icons and background colors.」白色在系統的綠色和橘色上不到3:1。
- 同一份資料在每張圖都用[同一種圖和同樣的顏色](https://developer.apple.com/design/human-interface-guidelines/charting-data)。產品的分類已經有自己的顏色（`Hue`）時，也用那一個。
- 標題寫量的是什麼。看得出結論時，[在下面用一句話寫出來](https://developer.apple.com/design/human-interface-guidelines/charting-data)。
- 圖的上面先寫數字，數字下面寫是哪段時間，都跟「健康」一樣（`segments-health-steps`）：數字 `largeTitle`，單位小而灰，時間是灰色的 `subheadline`，字都是 `medium`。實測：chart-number、chart-period-size、chart-period-colour、chart-period。
- 只看一眼的[小圖](https://developer.apple.com/design/human-interface-guidelines/charting-data)也照「[健康](https://support.apple.com/zh-tw/guide/iphone/iphe3d379c32/ios)」，釘選的卡片：數字 `title` 在前，圖在後，寬78、高52，數字和長條站在同一條線上；長條是 `systemGray5`，只有最後一條有顏色；沒有軸。旁邊的數字已經說了，所以每一條都寫 `.accessibilityHidden(true)`；寫在整張 `Chart` 上，旁白還是會一條一條念。模擬器量不到：數字是從 Apple 的圖量的，模擬器的「健康」沒有資料。
- 一打開時沒有選哪一天，寫整段時間的數字，跟「健康」一樣（`segments-health-steps`）。
- 手指在圖上移動時，用 `.chartXSelection` 在那一點加一條 `RuleMark`，並寫出那一點的數字。Apple 的「股市」就是[拖一條直線看那個時間的數字](https://developer.apple.com/design/human-interface-guidelines/charts)。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 要讀數字的圖 | 高290，跟「健康」的步數圖一樣（`system-screens-segments`）。長條有名稱的，用 `@ScaledMetric` 跟著字變高；下面有圖例的，只有月份和圖例那40跟著字變高 | 有：100，不管多寬。字最大時也是 | 刻度的數字疊在一起，讀不到 | iOS 壞掉：iosfaults-chart-height |
| 一個月一個月的圖，軸上的字 | 只寫「9月」，從哪一年到哪一年寫在圖的上面；字最大時隔一個月以上才寫一個 | 有：每個月都寫「2026年9月」 | 字最大時變成「2…」，讀不到是哪個月 | Apple 規範：[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「Keep text truncation to a minimum as font size increases.」；位置：跟「健康」一樣，時間在圖的上面（`segments-health-steps`） |

## 無障礙

- 每個點都要有[名稱和數值](https://developer.apple.com/design/human-interface-guidelines/charts)，日期寫全名，不寫「一」「二」。
- 同一個位置有好幾個 mark 時，例如幾條折線、疊起來的長條，寫在 mark 上的名稱不會被唸：iOS 合成一句「介於820到310之間，3個系列」，日期也不對（`chart-lines`）。在 `Chart` 上加 [`.accessibilityChildren`](https://developer.apple.com/documentation/swiftui/view/accessibilitychildren(children:))，一個月一個元素：「2026年9月」，「圖書室820人次、木工坊310人次、攝影棚540人次」。

## 參考

- Apple：[Charts](https://developer.apple.com/design/human-interface-guidelines/charts)、[Charting data](https://developer.apple.com/design/human-interface-guidelines/charting-data)、[Swift Charts](https://developer.apple.com/documentation/charts)
