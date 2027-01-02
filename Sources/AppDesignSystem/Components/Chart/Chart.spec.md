# Chart

用圖比較數量、看變化。層級：**原生**，直接用 [Swift Charts](https://developer.apple.com/documentation/charts)。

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
.chartForegroundStyleScale(domain: places.map(\.name))         // 有的地點這張圖可能沒有時才加這兩行，見「規則」
.chartSymbolScale(domain: places.map(\.name))
.chartXAxis { AxisMarks(format: .dateTime.month(), values: .stride(by: .month, count: isLargeText ? 3 : 2)) }
.chartBackground { chart in                                    // 月份和圖例要多高就多高，長條和線一直一樣高
    GeometryReader { place in
        let around = (place.size.height - chart.plotSize.height).rounded()
        Color.clear.onChange(of: around, initial: true) { aroundPlot = around }   // @State
    }
}
.frame(height: 250 + aroundPlot)

Chart(parts.filter { $0.count > 0 }) { part in                 // 疊起來的長條
    BarMark(                                                   // 下面還有一段的，從高1的地方開始，就有縫
        x: .value("月", part.month, unit: .month),
        yStart: .value("借出", Double(part.below) + (part.below > 0 ? perPoint : 0)),
        yEnd: .value("借出", Double(part.below + part.count))
    )
    .foregroundStyle(by: .value("主題", part.topic))
    if Double(part.count) >= 10 * perPoint {                   // 放得下形狀和縫的段才放
        let middle = Double(part.below) + Double(part.count) / 2
        PointMark(x: .value("月", part.month, unit: .month), y: .value("借出", middle))
            .symbol(by: .value("主題", part.topic))             // 段裡和圖例的形狀
            .foregroundStyle(.black)
    }
}
.chartBackground { chart in                                    // 高1是幾件，也放進 @State
    let things = { (y: CGFloat) in chart.value(atY: y, as: Double.self) ?? 0 }
    Color.clear.onChange(of: things(0) - things(1), initial: true) { perPoint = $1 }
}
.chartForegroundStyleScale(domain: topics.map(\.name))         // 顏色照主題的順序，不照資料裡誰先出現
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

- 顏色和圖例由 Swift Charts 給：沒有分類的圖是主色（`chart-chosen`），有分類的照它自己的順序，第一類是系統的藍，不是主色（`chart-lines`）。只有兩種自己指定：小圖，和已經有分類色（`Hue`）的東西。[不能只靠顏色分](https://developer.apple.com/design/human-interface-guidelines/charts)，所以折線加上 `.symbol(by:)`。
- 橫的長條，名稱寫在自己那一條的上面，`caption2`、灰色，跟 iOS 的刻度一樣：[Charts](https://developer.apple.com/design/human-interface-guidelines/charts)「placing a longer axis label, such as a category name, inside the plot area when doing so doesn’t obscure important information.」長條只佔四成（`height: .ratio(0.4)`），名稱放得進兩條中間，離自己那一條比較近。不用軸來寫：iOS 27 放在兩條中間的格線上，會被上面那一條蓋住。
- 疊起來的長條，段和段中間空一條縫，每一段裡再放一個 `PointMark`，圖例就有同樣的形狀；`BarMark` 加 `.symbol(by:)`，圖例還是圓點。[Charts](https://developer.apple.com/design/human-interface-guidelines/charts)：「in a bar chart that stacks marks in a single row or column, it’s common to assign a different color to each mark. In this design, adding separators between the marks can help people distinguish individual ones.」「One way to supplement color is to use different shapes or patterns to depict different parts of data.」縫寬1，模擬器量不到：模擬器的「設定」沒有「iPhone 儲存空間」，是在[那一頁的圖](https://support.apple.com/zh-tw/108429)上量的，卡片寬540點陣是370，縫1.6點陣。縫算在值裡：每一段從下面那一段的上緣再高1的地方開始，最上面還是總數（測試：testPartsOfABarAreApart）。不用 `.offset(x:yStart:yEnd:)`：在 iOS 27.3 的錄影裡，上一段結束的下一個像素就是下一段，沒有縫。形狀的大小是 iOS 給點的，最高的9，字級再大也不變；放不下形狀和縫的段，不到10的，不放形狀，0的不畫；黑色：[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)「it’s important that there’s enough contrast between foreground text and icons and background colors.」白色在系統的綠色和橘色上不到3:1。
- 同一份資料在每張圖都用[同一種圖和同樣的顏色](https://developer.apple.com/design/human-interface-guidelines/charting-data)。有的分類不是每張圖、每一格都有時，加 `.chartForegroundStyleScale(domain: 全部的名稱)`；有形狀的，折線和疊起來的長條都是，再加 `.chartSymbolScale(domain: 全部的名稱)`。沒寫的話，iOS 只看這張圖裡有的（[automatic](https://developer.apple.com/documentation/charts/scaledomain/automatic)「infers the scale domain from data」），誰先出現，誰就拿第一個顏色和形狀；少了一類，後面的都會換掉。看得出來的地方：`chart-stacked` 的「園藝」，第一個月沒有，還是第三個顏色和三角形。測試：testPartsOfABarAreApart、testLineKeepsItsColourAndShape。
- 標題寫量的是什麼。看得出結論時，[在下面用一句話寫出來](https://developer.apple.com/design/human-interface-guidelines/charting-data)。
- 圖的上面先寫數字，數字下面寫是哪段時間，都跟「健康」一樣（`segments-health-steps`）：數字 `largeTitle`，單位小而灰（[圖](https://support.apple.com/zh-tw/guide/iphone/iphe3d379c32/ios)），時間是灰色的 `subheadline`，字都是 `medium`。實測：chart-number、chart-period-size、chart-period-colour、chart-period。
- 只看一眼的[小圖](https://developer.apple.com/design/human-interface-guidelines/charting-data)也照「[健康](https://support.apple.com/zh-tw/guide/iphone/iphe3d379c32/ios)」，釘選的卡片：數字 `title` 在前，圖在後，寬78、高52，數字和長條站在同一條線上；長條是 `systemGray5`，只有最後一條有顏色；沒有軸。模擬器量不到：數字是從 Apple 的圖量的，模擬器的「健康」沒有資料。
- 一打開時沒有選哪一天，寫的是整段時間，跟「健康」一樣（`segments-health-steps`）。
- 手指在圖上移動時，用 `.chartXSelection` 在那一點加一條 `RuleMark`，並寫出那一點的數字。線是灰的，在長條和折線的後面：`.foregroundStyle(Color.gray.opacity(0.3)).zIndex(-1)`，照 [Apple 的寫法](https://developer.apple.com/videos/play/wwdc2023/10037/)「I set its Z index to be lower than the default 0 value to make sure the rule mark stays behind the line marks」（測試：testLineOfTheChosenDayIsNoPartOfItsBar）。Apple 的「股市」就是[拖一條直線看那個時間的數字](https://developer.apple.com/design/human-interface-guidelines/charts)。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 要讀數字的圖 | 高290，跟「健康」的步數圖一樣（`system-screens-segments`）。長條有名稱的，用 `@ScaledMetric` 跟著字變高；下面有月份和圖例的，扣掉平常字級的那40，圖的本體一直高250，月份和圖例要多高就多高（測試：testPartsOfABarAreApart）。最上面的數字有一半在圖的本體上面，上面多留那一半，不然字最大時會碰到卡片的邊或上面的字 | 有：100，不管多寬。字最大時也是 | 刻度的數字疊在一起，讀不到 | iOS 壞掉：iosfaults-chart-height |
| 一個月一個月的圖，軸上的字 | 只寫幾月，不寫年；從哪一年到哪一年寫在圖的上面；字最大時隔更多個月才寫一個 | 有：每個月都寫「2026年9月」 | 字最大時變成「2…」，讀不到是哪個月 | Apple 規範：[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「Keep text truncation to a minimum as font size increases.」；實測：chart-months-period、chart-months-period-size；位置：跟「健康」一樣，時間在圖的上面（`segments-health-steps`）；量的是這一行，軸上的字看 `chart-lines`、`chart-stacked` 的最大字級，每一個都讀得完 |

## 無障礙

- 每個點都要有[名稱和數值](https://developer.apple.com/design/human-interface-guidelines/charts)，日期寫全名，不寫「一」「二」。
- 同一個位置有好幾個 mark 時，例如幾條折線、疊起來的長條，寫在 mark 上的名稱不會被唸：iOS 合成一句「介於820到310之間，3個系列」，日期也不對（`chart-lines`）。在 `Chart` 上加 [`.accessibilityChildren`](https://developer.apple.com/documentation/swiftui/view/accessibilitychildren(children:))，一個月一個元素：「2026年9月」，「圖書室820人次、木工坊310人次、攝影棚540人次」。
