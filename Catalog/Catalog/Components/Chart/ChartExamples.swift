import AppDesignSystem
import Charts
import SpecRecorder
import SwiftUI

enum ChartExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "chosen": LoansPerDay()
        case "lines": VisitorsPerMonth()
        case "places": LoansPerPlace()
        case "stacked": LoansPerTopic()
        case "empty": NoAnswersYet()
        case "shapes": Shapes()
        default: MissingExample(id: id)
        }
    }
}

private struct LoansPerDay: View {
    private struct Day: Identifiable {
        let id: Date
        let count: Int
    }

    private static let days = [42, 38, 51, 47, 66, 93, 71].enumerated().map { index, count in
        Day(id: Calendar.current.date(byAdding: .day, value: index - 6, to: SampleData.today)!, count: count)
    }

    private static let total = days.map(\.count).reduce(0, +)

    @Environment(\.dynamicTypeSize) private var size
    /// As in `MonthByMonth`: a long date of a chosen day would reach the uppermost number.
    @ScaledMetric(relativeTo: .caption2) private var above = CGFloat.halfOfNumber
    /// As while a finger rests on the sixth day.
    @State private var selection: Date? = Self.days[5].id

    var body: some View {
        List {
            Section("借出的器材") {
                VStack(alignment: .leading, spacing: .periodToChart + above - .halfOfNumber) {
                    // Right below the number stands the time that it is about, as in Health: `segments-health-steps`.
                    VStack(alignment: .leading, spacing: 0) {
                        Count(selected?.count ?? Self.total, font: .largeTitle, unitFont: .body)
                        Text(selected.map(name) ?? "最近7天")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color(.secondaryLabel))
                    }
                    .accessibilityElement(children: .combine)
                    Chart {
                        ForEach(Self.days) { day in
                            BarMark(x: .value("日期", day.id, unit: .day), y: .value("借出", day.count))
                                .accessibilityLabel(name(day))
                                .accessibilityValue("\(day.count)件")
                        }
                        // Grey and behind the bar, as Apple writes it, or it cannot be told from a bar of its colour:
                        // https://developer.apple.com/videos/play/wwdc2023/10037/
                        if let selected {
                            RuleMark(x: .value("日期", selected.id, unit: .day))
                                .foregroundStyle(Color.gray.opacity(0.3))
                                .zIndex(-1)
                                .accessibilityHidden(true)
                        }
                    }
                    // The name of the last day reaches below the 0 of the other axis when the text is large.
                    .chartXAxis {
                        AxisMarks(
                            format: .dateTime.day(), values: .stride(by: .day, count: size.isAccessibilitySize ? 4 : 2)
                        )
                    }
                    .chartXSelection(value: $selection)
                    .frame(height: .chartToRead)
                    .spec("Chart", label: "借出的器材", usage: "Chart(days) { day in … }")
                }
            }
        }
    }

    private var selected: Day? {
        selection.flatMap { date in Self.days.first { Calendar.current.isDate($0.id, inSameDayAs: date) } }
    }

    private func name(_ day: Day) -> String {
        day.id.formatted(.dateTime.year().month().day().weekday(.wide))
    }
}

private struct VisitorsPerMonth: View {
    private struct Month: Identifiable {
        let place: String
        let month: Date
        let count: Int

        var id: String { place + month.formatted(.iso8601) }
    }

    private static let places: [(name: String, counts: [Int])] = [
        ("圖書室", [820, 760, 910, 1_040, 1_120, 1_210]),
        ("木工坊", [310, 340, 420, 390, 520, 610]),
        ("攝影棚", [540, 480, 450, 380, 360, 330]),
    ]

    private let months: [Month] = places.flatMap { place, counts in
        counts.enumerated().map { index, count in
            Month(
                place: place, month: Calendar.current.date(byAdding: .month, value: index - 6, to: SampleData.today)!,
                count: count
            )
        }
    }

    private var values: [Date: [String]] {
        Dictionary(grouping: months, by: \.month).mapValues { $0.map { "\($0.place)\($0.count.formatted())人次" } }
    }

    var body: some View {
        List {
            Section {
                MonthByMonth(values: values, step: 2, stepOfLargeText: 3) {
                    Chart(months) { month in
                        LineMark(x: .value("月", month.month, unit: .month), y: .value("人次", month.count))
                            .foregroundStyle(by: .value("地點", month.place))
                            .symbol(by: .value("地點", month.place))
                    }
                }
            } header: {
                Text("每個月的人次")
            } footer: {
                Text("圖書室從十月起越來越多，攝影棚一直減少。")
            }
        }
    }
}

private struct LoansPerPlace: View {
    /// Six names need more room when they are larger.
    @ScaledMetric private var height = CGFloat.chartToRead
    /// The first name begins above the plot, by as much as it is higher than half the room between two bars.
    @ScaledMetric(relativeTo: .caption2) private var above: CGFloat = 5
    private let places = [
        ("攝影棚", 412), ("東館櫃台", 356), ("活動中心", 233), ("木工坊", 148), ("圖書室", 91), ("屋頂菜園", 44),
    ]

    var body: some View {
        List {
            Section("二月從哪裡借出") {
                Chart(places, id: \.0) { place, count in
                    // Thin enough that a name fits between two bars, nearer to its own.
                    BarMark(x: .value("借出", count), y: .value("地點", place), height: .ratio(0.4))
                        .accessibilityLabel(place)
                        .accessibilityValue("\(count)件")
                        // The axis of iOS 27 puts a name on the line between two bars, where the upper one covers it.
                        .annotation(position: .top, alignment: .leading) {
                            Text(place).font(.caption2).foregroundStyle(.secondary).accessibilityHidden(true)
                        }
                }
                .chartYAxis(.hidden)
                .padding(.top, above)
                .frame(height: height)
            }
        }
    }
}

private struct LoansPerTopic: View {
    private struct Part: Identifiable {
        let topic: String
        let month: Date
        let count: Int
        /// How many lie below it in the same bar.
        let below: Int

        var id: String { month.formatted(.iso8601) + topic }
    }

    /// As wide as between the parts of the storage of an iPhone in Settings: Chart.spec.md.
    private static let gap: CGFloat = 1
    /// The highest shape of iOS, which does not grow with the text. Measured: Chart.spec.md.
    private static let shape: CGFloat = 9

    private static let topics: [(name: String, shape: BasicChartSymbolShape, counts: [Int])] = [
        ("攝影", .circle, [120, 134, 151, 162]), ("露營", .square, [60, 82, 74, 98]),
        // One that nobody borrowed in the first month, and a part that is too low for its shape.
        ("園藝", .triangle, [0, 44, 63, 87]), ("天文", .diamond, [48, 6, 52, 41]),
    ]

    private static let parts: [Part] = {
        var parts: [Part] = []
        for index in 0..<4 {
            let month = Calendar.current.date(byAdding: .month, value: index - 4, to: SampleData.today)!
            var below = 0
            for topic in topics {
                let count = topic.counts[index]
                parts.append(Part(topic: topic.name, month: month, count: count, below: below))
                below += count
            }
        }
        return parts
    }()

    /// How high one thing that was borrowed is in the chart.
    @State private var heightOfOne: CGFloat = 0

    private var values: [Date: [String]] {
        Dictionary(grouping: Self.parts, by: \.month).mapValues { $0.map { "\($0.topic)\($0.count.formatted())件" } }
    }

    var body: some View {
        List {
            Section("四個主題每個月的借用") {
                MonthByMonth(values: values, step: 1, stepOfLargeText: 2) {
                    // Without a height a part would still be a line, as high as the gap.
                    Chart(Self.parts.filter { $0.count > 0 }) { part in
                        BarMark(
                            x: .value("月", part.month, unit: .month),
                            yStart: .value("借出", part.below), yEnd: .value("借出", part.below + part.count)
                        )
                        .foregroundStyle(by: .value("主題", part.topic))
                        // The upper edge of each part comes down: 「adding separators between the marks can help people
                        // distinguish individual ones」,
                        // https://developer.apple.com/design/human-interface-guidelines/charts
                        // It does nothing without `yStart:` and `yEnd:` above: 「The yStart and yEnd offset values apply
                        // only to marks that have such properties」,
                        // https://developer.apple.com/documentation/charts/chartcontent/offset(x:ystart:yend:)
                        .offset(x: 0, yStart: 0, yEnd: Self.gap)
                        if CGFloat(part.count) * heightOfOne - Self.gap >= Self.shape { symbol(of: part) }
                    }
                    .chartBackground { chart in
                        let one = (chart.position(forY: 0) ?? 0) - (chart.position(forY: 1) ?? 0)
                        Color.clear.onChange(of: one, initial: true) { heightOfOne = one }
                    }
                    // Otherwise the colours follow the order in the data, where a topic that begins later comes last.
                    .chartForegroundStyleScale(domain: Self.topics.map(\.name))
                    .chartSymbolScale(domain: Self.topics.map(\.name), range: Self.topics.map(\.shape))
                }
            }
        }
    }

    /// In the middle of its part. A bar has no shape of its own, and only a point gives the legend one.
    private func symbol(of part: Part) -> some ChartContent {
        PointMark(x: .value("月", part.month, unit: .month), y: .value("借出", part.below + part.count / 2))
            .symbol(by: .value("主題", part.topic))
            // White is below 3:1 on the green and the orange of iOS, in light and in dark mode: 「it’s important that
            // there’s enough contrast between foreground text and icons and background colors」,
            // https://developer.apple.com/design/human-interface-guidelines/accessibility
            .foregroundStyle(.black)
            .accessibilityHidden(true)
    }
}

/// A chart with several marks for each month, and a legend.
private struct MonthByMonth<Content: View>: View {
    /// What VoiceOver says of each month.
    let values: [Date: [String]]
    /// How many months lie between two names on the axis.
    let step: Int
    let stepOfLargeText: Int
    @ViewBuilder let chart: Content

    @Environment(\.dynamicTypeSize) private var size
    /// The names of the months and the legend, which has more lines when the text is large.
    @State private var aroundPlot: CGFloat = 0
    /// The uppermost number stands half above the plot. The largest text reaches up to the period without this.
    @ScaledMetric(relativeTo: .caption2) private var above = CGFloat.halfOfNumber

    private var months: [Date] { values.keys.sorted() }

    var body: some View {
        VStack(alignment: .leading, spacing: .periodToChart + above - .halfOfNumber) {
            // The year stands here. On the axis iOS writes it with every month, and cuts it to 「2…」 when the text is
            // large. Health says above the chart, too, what time it is about: `segments-health-steps`.
            if let first = months.first, let last = months.last {
                Text((first..<last).formatted(.interval.year().month()))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color(.secondaryLabel))
            }
            chart
                .chartXAxis { AxisMarks(format: .dateTime.month(), values: .stride(by: .month, count: every)) }
                .chartBackground { chart in
                    GeometryReader { place in
                        let around = (place.size.height - chart.plotSize.height).rounded()
                        Color.clear.onChange(of: around, initial: true) { aroundPlot = around }
                    }
                }
                // The plot stays as high as with the usual text, or its numbers touch: `iosfaults-chart-height`.
                .frame(height: CGFloat.plotOfMonths + aroundPlot)
                // Of several marks in one place iOS makes one sentence with wrong days. What is written at the marks is
                // not in it: `chart-lines`.
                .accessibilityChildren {
                    HStack(spacing: 0) {
                        ForEach(months, id: \.self) { month in
                            Rectangle()
                                .accessibilityLabel(month.formatted(.dateTime.year().month()))
                                .accessibilityValue(values[month, default: []].joined(separator: "、"))
                        }
                    }
                }
        }
    }

    private var every: Int { size.isAccessibilitySize ? stepOfLargeText : step }
}

private struct NoAnswersYet: View {
    var body: some View {
        List {
            Section("課後問卷") {
                ContentStateRow(.empty("沒有回覆", description: "下課後會寄出問卷，填完就會出現在這裡。"))
            }
            Section("借出的器材") {
                LabeledContent("最近7天", value: "408件")
            }
        }
    }
}

/// A number and its unit as Health writes them: the unit is smaller and grey.
private struct Count: View {
    private let count: Int
    private let font: Font
    private let unitFont: Font

    init(_ count: Int, font: Font, unitFont: Font) {
        self.count = count
        self.font = font
        self.unitFont = unitFont
    }

    var body: some View {
        let unit = Text("件").font(unitFont).foregroundStyle(Color(.secondaryLabel))
        Text("\(Text(count, format: .number).font(font))\(unit)").fontWeight(.medium)
    }
}

extension CGFloat {
    /// As high as the chart of steps in Health: `system-screens-segments`. iOS alone makes every chart 100 high, and
    /// then the numbers of its axis cannot be read with the largest text: `iosfaults-chart-height`.
    static let chartToRead: CGFloat = 290
    /// What is left of it when the names of the months and the legend below them have the usual text: 40.
    static let plotOfMonths = chartToRead - 40
    /// Half a line of `caption2`, the text of iOS beside a chart, with the usual text.
    static let halfOfNumber: CGFloat = 6.5
    /// Between the period and the chart below it, as in Health. Measured: `chart-period`.
    static let periodToChart: CGFloat = 2
}

/// Only the shape counts here, so there are no axes. As on a card of Health that is pinned.
private struct Shapes: View {
    /// As large as the chart on that card, in Apple's picture of it: Chart.spec.md.
    private static let chart = CGSize(width: 78, height: 52)

    var body: some View {
        List {
            card("最近7天借出", [42, 38, 51, 47, 66, 93, 71])
            card("最近7天逾期", [3, 2, 2, 1, 0, 1, 0])
        }
    }

    private func card(_ title: String, _ counts: [Int]) -> some View {
        Section(title) {
            // The number first and the chart behind it, on the line of the number, as in Health:
            // https://support.apple.com/zh-tw/guide/iphone/iphe3d379c32/ios
            HStack(alignment: .lastTextBaseline) {
                Count(counts.reduce(0, +), font: .title, unitFont: .subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Chart(Array(counts.enumerated()), id: \.offset) { day, count in
                    BarMark(x: .value("日", "\(day + 1)"), y: .value(title, count))
                        // Only today has a colour.
                        .foregroundStyle(day == counts.count - 1 ? Color.accentColor : Color(.systemGray5))
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(width: Self.chart.width, height: Self.chart.height)
                // The number beside it already says it.
                .accessibilityHidden(true)
            }
        }
    }
}
