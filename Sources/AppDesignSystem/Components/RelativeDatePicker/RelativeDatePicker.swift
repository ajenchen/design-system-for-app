import SpecRecorder
import SwiftUI

/// Chooses which days a filter lets through, for a `Form` or `List`: a menu says how, and below it stands what the
/// choice still needs, a date, two dates or a range, as in Calendar below 「結束重複」. Rules: RelativeDatePicker.spec.md.
public struct RelativeDatePicker: View {
    private enum Choice: CaseIterable {
        case off, today, on, before, after, between, relative, notSet
    }

    private let title: String
    @Binding private var selection: DateFilter?
    /// `nil` where people cannot look for what has no date.
    private let isNotSet: Binding<Bool>?
    @Environment(\.pageCalendar) private var calendar
    @Environment(\.today) private var today

    /// - Parameter selection: `nil` when the date does not matter.
    public init(_ title: LocalizedStringResource, selection: Binding<DateFilter?>) {
        self.init(String(localized: title), selection: selection)
    }

    @_disfavoredOverload
    public init(_ title: String, selection: Binding<DateFilter?>) {
        self.init(title, selection: selection, isNotSet: nil)
    }

    /// For a condition of `FilterEditor`: 「沒有日期」 is one more choice.
    init(_ title: String, selection: Binding<DateFilter?>, isNotSet: Binding<Bool>?) {
        self.title = title
        _selection = selection
        self.isNotSet = isNotSet
    }

    public var body: some View {
        Picker(title, selection: choice) {
            ForEach(Choice.allCases.filter { $0 != .notSet || isNotSet != nil }, id: \.self) { Text(name($0)) }
        }
        .spec("RelativeDatePicker", label: title, usage: "RelativeDatePicker(\"\(title)\", selection: $filter)")
        switch ordered {
        case nil, .today:
            EmptyView()
        case .on(let date):
            picker("日期", date) { selection = .on($0) }
        case .before(let date):
            picker("日期", date) { selection = .before($0) }
        case .after(let date):
            picker("日期", date) { selection = .after($0) }
        case .between(let first, let last):
            picker("開始", first) { selection = .between($0, last.following(first, to: $0, calendar: calendar)) }
            picker("結束", last, from: first) { selection = .between(first, $0) }
        // One case for both: with two, the row would be another one after 「未來」, and its wheel would close.
        case .next(let number, let unit), .last(let number, let unit):
            row(RelativeRange(isPast: isPast, number: number, unit: unit))
        }
    }

    private func picker(
        _ label: String.LocalizationValue, _ date: Date, from first: Date = .distantPast, set: @escaping (Date) -> Void
    ) -> some View {
        DatePickerRow(
            word(label, in: "RelativeDatePicker"), selection: Binding { date } set: { set($0) }, in: first...,
            displayedComponents: .date
        )
    }

    /// The earlier day is the start, in whatever order the app has the two: what passes does not depend on it either.
    private var ordered: DateFilter? {
        guard case .between(let one, let other) = selection, other < one else { return selection }
        return .between(other, one)
    }

    private var isPast: Bool { if case .last = selection { true } else { false } }

    private func row(_ range: RelativeRange) -> some View {
        RelativeRangeRow(range: Binding { range } set: { selection = $0.filter })
    }

    private func name(_ choice: Choice) -> String {
        switch choice {
        case .off: word("關閉", in: "RelativeDatePicker")
        case .today: word("今天", in: "RelativeDatePicker")
        case .on: word("於日期", in: "RelativeDatePicker")
        case .before: word("早於日期", in: "RelativeDatePicker")
        case .after: word("晚於日期", in: "RelativeDatePicker")
        case .between: word("指定範圍", in: "RelativeDatePicker")
        case .relative: word("相對範圍", in: "RelativeDatePicker")
        case .notSet: word("沒有日期", in: "RelativeDatePicker")
        }
    }

    /// What the date starts with. The one that is there stays when people only change how to compare with it.
    private var day: Date {
        switch ordered {
        case .on(let date), .before(let date), .after(let date), .between(let date, _): date
        case nil, .today, .next, .last: today
        }
    }

    private var choice: Binding<Choice> {
        Binding {
            if isNotSet?.wrappedValue == true { return .notSet }
            return switch selection {
            case nil: .off
            case .today: .today
            case .on: .on
            case .before: .before
            case .after: .after
            case .between: .between
            case .next, .last: .relative
            }
        } set: { choice in
            // The menu also tells when people choose what is chosen already.
            guard choice != self.choice.wrappedValue else { return }
            withAnimation {
                isNotSet?.wrappedValue = choice == .notSet
                selection = switch choice {
                case .off, .notSet: nil
                case .today: .today
                case .on: .on(day)
                case .before: .before(day)
                case .after: .after(day)
                case .between: .between(day, day)
                case .relative: .next(1, .week)
                }
            }
        }
    }
}
