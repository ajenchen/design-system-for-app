import AppDesignSystem
import SpecRecorder
import SwiftUI

enum WritingExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "buttons": Comparisons(pairs: buttons)
        case "problems": Comparisons(pairs: problems)
        case "nothing": NoValue(rows: nothing)
        case "numbers": DatesAndNumbers()
        default: MissingExample(id: id)
        }
    }

    private static let buttons = [
        Pair("按鈕寫動詞", good: "傳送驗證碼", bad: "確定"),
        Pair("按下去正在做", good: "送出中⋯", bad: "請稍候"),
        Pair("其他正在做", good: "正在載入器材", bad: "載入中⋯"),
        Pair("還要再填的選單項目", good: "搬移⋯", bad: "搬移..."),
        Pair("開關：說開啟會怎樣", good: "歸還前提醒", bad: "是否啟用提醒功能"),
    ]

    private static let problems = [
        Pair("沒做成", good: "無法載入器材", bad: "哎呀，我們無法載入你的器材"),
        Pair("填錯，說怎麼改", good: "至少要8個字", bad: "密碼無效"),
        Pair("空的，說怎麼開始", good: "沒有喜好項目。加入常借的器材，就會出現在這裡。", bad: "這裡空空的"),
        Pair("要到iOS的設定去改", good: "前往「設定」", bad: "請到設定 > 通知"),
    ]

    private static let nothing = [
        ("提示", "無", "「沒有」也是一個可以選的選項"),
        ("生日", "未設定", "該有人填，還沒填"),
        ("重複", "永不", "不會再發生"),
    ]
}

private struct Pair {
    let rule: String
    let good: String
    let bad: String

    init(_ rule: String, good: String, bad: String) {
        self.rule = rule
        self.good = good
        self.bad = bad
    }
}

private struct Comparisons: View {
    let pairs: [Pair]

    var body: some View {
        List(pairs, id: \.rule) { pair in
            Section(pair.rule) {
                line(pair.good, "建議", "checkmark.circle", .success)
                line(pair.bad, "避免", "xmark.circle", .error)
            }
        }
    }

    private func line(_ text: String, _ verdict: String, _ symbol: String, _ color: ColorToken) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color.color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(verdict)：\(text)")
    }
}

private struct NoValue: View {
    let rows: [(name: String, word: String, meaning: String)]

    var body: some View {
        List(rows, id: \.name) { row in
            Section {
                LabeledContent(row.name, value: row.word)
            } footer: {
                Text(row.meaning)
            }
        }
    }
}

private struct DatesAndNumbers: View {
    private let today = SampleData.today
    private let end = SampleData.today.addingTimeInterval(4 * 24 * 60 * 60)

    var body: some View {
        List {
            Section("日期和時間") {
                line("今天", today.dayText(today: today), ".dayText()")
                line("別的日子", end.dayText(today: today), ".dayText()")
                line("一列的最後面", end.dayText(.numeric, today: today), ".dayText(.numeric)")
                line("日子和時間", end.dayText(withTime: true, today: today), ".dayText(withTime: true)")
                line("要知道星期", today.formatted(.dateTime.year().month().day().weekday()), "….weekday()")
                line("時間", today.formatted(.dateTime.hour().minute()), ".dateTime.hour().minute()")
                line("一段時間", (today..<end).formatted(.interval.year().month().day()), ".interval.….day()")
            }
            Section("數字") {
                line("千以上的數字", 1280.formatted(), ".formatted()")
                line("錢", 1280.formatted(price), ".currency(code: \"TWD\").precision(.fractionLength(0))")
            }
        }
    }

    private var price: IntegerFormatStyle<Int>.Currency {
        .currency(code: "TWD").precision(.fractionLength(0))
    }

    private func line(_ use: String, _ text: String, _ code: String) -> some View {
        LabeledContent {
            Text(text)
        } label: {
            Text(use)
            Text(code)
        }
    }
}
