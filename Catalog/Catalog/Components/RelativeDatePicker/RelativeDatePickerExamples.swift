import AppDesignSystem
import SwiftUI

enum RelativeDatePickerExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "menu": LoanFilter()
        case "before": LoanFilter(due: .before(SampleData.today))
        case "range": LoanFilter(due: .between(day(-6), day(2)))
        case "relative", "relative-open": LoanFilter(borrowed: .last(2, .month))
        case "longest": LongestFilter()
        default: MissingExample(id: id)
        }
    }

    fileprivate static func day(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: SampleData.today) ?? SampleData.today
    }
}

private struct LoanFilter: View {
    @State var due: DateFilter?
    @State var borrowed: DateFilter?

    var body: some View {
        Form {
            RelativeDatePicker("歸還日", selection: $due)
                .accessibilityIdentifier("due")
            RelativeDatePicker("借出日", selection: $borrowed)
        }
    }
}

/// A field that people named themselves, and the longest dates there are.
private struct LongestFilter: View {
    private typealias Days = RelativeDatePickerExamples
    @State private var due: DateFilter? = .between(Days.day(267), Days.day(295))

    var body: some View {
        Form { RelativeDatePicker("整組露營器材最晚要歸還到東館一樓服務櫃台的日期", selection: $due) }
    }
}
