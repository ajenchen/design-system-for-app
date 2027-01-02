@testable import AppDesignSystem
import XCTest

/// Which days a filter lets through, where the clocks change and where a month or a year ends.
final class RelativeDatePickerTests: XCTestCase {
    /// On these days the clocks go from 0:00 to 1:00, so they have no midnight. In Taipei they never change.
    private static let changes = [
        ("Asia/Beirut", (2026, 3, 29)), ("America/Havana", (2026, 3, 8)), ("America/Santiago", (2026, 9, 6)),
        ("Africa/Cairo", (2026, 4, 24)), ("Asia/Taipei", (2026, 6, 15)),
    ]
    private static let ends = [(2026, 12, 31), (2027, 1, 1), (2028, 2, 29), (2027, 2, 28), (2026, 10, 31)]

    private func calendar(_ zone: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
        return calendar
    }

    private func date(_ day: (Int, Int, Int), plus days: Int = 0, hour: Int = 12, _ calendar: Calendar) throws -> Date {
        let parts = DateComponents(year: day.0, month: day.1, day: day.2 + days, hour: hour)
        return try XCTUnwrap(calendar.date(from: parts))
    }

    func testEveryDayAroundAnother() throws {
        for (zone, change) in Self.changes {
            let calendar = try calendar(zone)
            for day in Self.ends.map({ ($0, 0) }) + (-3...3).map({ (change, $0) }) {
                for (other, hour) in (-4...4).flatMap({ other in [0, 12, 23].map { (other, $0) } }) {
                    let chosen = try date(day.0, plus: day.1, calendar)
                    let end = try date(day.0, plus: day.1 + 2, calendar)
                    let moment = try date(day.0, plus: day.1 + other, hour: hour, calendar)
                    let expected: [(DateFilter, Bool)] = [
                        (.today, other == 0), (.on(chosen), other == 0), (.before(chosen), other < 0),
                        (.after(chosen), other > 0), (.between(chosen, end), 0...2 ~= other),
                        (.between(end, chosen), 0...2 ~= other), (.next(3, .day), 0...3 ~= other),
                        (.last(3, .day), -3...0 ~= other),
                    ]
                    for (filter, passes) in expected {
                        let which = "\(filter), \(zone), \(day), \(other) days later at \(hour)"
                        XCTAssertEqual(filter.contains(moment, today: chosen, calendar: calendar), passes, which)
                        // What a query finds that is written with the limits.
                        let (from, before) = filter.limits(today: chosen, calendar: calendar)
                        let isFound = from.map { moment >= $0 } ?? true && before.map { moment < $0 } ?? true
                        XCTAssertEqual(isFound, passes, "With the limits: \(which)")
                    }
                }
            }
        }
    }

    /// A month has no 31st, and most years no 29 February.
    func testMonthsAndYearsOfAnotherLength() throws {
        let calendar = try calendar("Asia/Taipei")
        let expected: [(DateFilter, (Int, Int, Int), (Int, Int, Int), (Int, Int, Int))] = [
            (.next(1, .month), (2027, 1, 31), (2027, 1, 31), (2027, 2, 28)),
            (.last(1, .month), (2027, 3, 31), (2027, 2, 28), (2027, 3, 31)),
            (.last(1, .year), (2028, 2, 29), (2027, 2, 28), (2028, 2, 29)),
            (.next(1, .week), (2026, 12, 28), (2026, 12, 28), (2027, 1, 4)),
            (.last(2, .week), (2027, 1, 4), (2026, 12, 21), (2027, 1, 4)),
        ]
        for (filter, today, first, last) in expected {
            let limits = filter.limits(today: try date(today, calendar), calendar: calendar)
            XCTAssertEqual(limits.from, try date(first, hour: 0, calendar), "\(filter)")
            XCTAssertEqual(limits.before, try date(last, plus: 1, hour: 0, calendar), "\(filter)")
        }
    }

    /// The same moment is another day somewhere else.
    func testDayOfThePage() throws {
        let (taipei, honolulu) = (try calendar("Asia/Taipei"), try calendar("Pacific/Honolulu"))
        let night = try date((2027, 1, 1), hour: 1, taipei)
        XCTAssertTrue(DateFilter.on(night).contains(try date((2027, 1, 1), hour: 23, taipei), calendar: taipei))
        XCTAssertFalse(DateFilter.on(night).contains(try date((2027, 1, 1), hour: 23, taipei), calendar: honolulu))
    }
}
