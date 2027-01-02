import Foundation

/// Which days a filter lets through: what a smart list of Reminders offers. The relative ones move along with today.
/// Rules: RelativeDatePicker.spec.md.
public enum DateFilter: Hashable, Codable, Sendable {
    case today
    case on(Date)
    /// Earlier than this day.
    case before(Date)
    /// Later than this day.
    case after(Date)
    /// From one day to the other, both included, whichever of them comes first.
    case between(Date, Date)
    /// From today to so much later, both included.
    case next(Int, Unit)
    /// From so much earlier to today, both included.
    case last(Int, Unit)

    public enum Unit: String, CaseIterable, Codable, Sendable {
        case day, week, month, year
    }

    /// - Parameters:
    ///   - today: Only for previews and tests.
    ///   - calendar: The one of the page with its time zone, when it has others than the phone.
    public func contains(_ date: Date, today: Date = .now, calendar: Calendar = .current) -> Bool {
        let (from, before) = limits(today: today, calendar: calendar)
        if let from, date < from { return false }
        if let before, date >= before { return false }
        return true
    }

    /// For a query, the same as `contains`: what passes is not earlier than `from`, and earlier than `before`. That one is
    /// where the day after the last one begins, so the whole last day passes. `nil` where there is no limit.
    public func limits(today: Date = .now, calendar: Calendar = .current) -> (from: Date?, before: Date?) {
        func day(_ date: Date, plus number: Int = 0, _ unit: Unit = .day) -> Date {
            let start = calendar.startOfDay(for: date)
            // Where the clocks change at midnight one day begins at 1:00. The days that are counted from it do not.
            return calendar.startOfDay(for: calendar.date(byAdding: unit.component, value: number, to: start) ?? start)
        }
        return switch self {
        case .today: (day(today), day(today, plus: 1))
        case .on(let date): (day(date), day(date, plus: 1))
        case .before(let date): (nil, day(date))
        case .after(let date): (day(date, plus: 1), nil)
        case .between(let first, let last): (day(min(first, last)), day(max(first, last), plus: 1))
        case .next(let number, let unit): (day(today), day(day(today, plus: number, unit), plus: 1))
        case .last(let number, let unit): (day(today, plus: -number, unit), day(today, plus: 1))
        }
    }

    /// Short enough for a filter button: 「過去30天」, 「早於2027年3月8日」.
    public func title(calendar: Calendar = .current) -> String {
        switch self {
        case .today: word("今天", in: "RelativeDatePicker")
        case .on(let date): text(date, date, calendar)
        case .before(let date): word("早於\(text(date, date, calendar))", in: "RelativeDatePicker")
        case .after(let date): word("晚於\(text(date, date, calendar))", in: "RelativeDatePicker")
        case .between(let first, let last): text(min(first, last), max(first, last), calendar)
        case .next(let number, .day): word("未來\(number)天", in: "RelativeDatePicker")
        case .next(let number, .week): word("未來\(number)週", in: "RelativeDatePicker")
        case .next(let number, .month): word("未來\(number)個月", in: "RelativeDatePicker")
        case .next(let number, .year): word("未來\(number)年", in: "RelativeDatePicker")
        case .last(let number, .day): word("過去\(number)天", in: "RelativeDatePicker")
        case .last(let number, .week): word("過去\(number)週", in: "RelativeDatePicker")
        case .last(let number, .month): word("過去\(number)個月", in: "RelativeDatePicker")
        case .last(let number, .year): word("過去\(number)年", in: "RelativeDatePicker")
        }
    }

    /// Always with the year, as Health writes above a chart: `segments-health-steps`. The format itself leaves out what both
    /// days have in common.
    private func text(_ first: Date, _ last: Date, _ calendar: Calendar) -> String {
        let format = Date.IntervalFormatStyle(calendar: calendar, timeZone: calendar.timeZone)
        return (first..<last).formatted(format.year().month().day())
    }
}

extension DateFilter.Unit {
    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }

    /// Alone in its column of the wheel.
    var title: String {
        switch self {
        case .day: word("天", in: "RelativeDatePicker")
        case .week: word("週", in: "RelativeDatePicker")
        case .month: word("個月", in: "RelativeDatePicker")
        case .year: word("年", in: "RelativeDatePicker")
        }
    }
}
