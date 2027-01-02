@testable import AppDesignSystem
import XCTest

/// How an end follows its start, and which dates can be chosen.
final class DatePickerTests: XCTestCase {
    private var newYork: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) throws -> Date {
        try XCTUnwrap(newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    /// On 8 March 2026 the clocks go an hour forward.
    func testEndKeepsItsDistance() throws {
        let moves = [
            (try date(2026, 3, 6, 10), try date(2026, 3, 7, 11), try date(2026, 3, 7, 10), try date(2026, 3, 8, 11)),
            (try date(2026, 3, 7, 10), try date(2026, 3, 8, 11), try date(2026, 3, 6, 10), try date(2026, 3, 7, 11)),
            (try date(2027, 1, 30, 9), try date(2027, 2, 2, 9), try date(2027, 2, 27, 9), try date(2027, 3, 2, 9)),
            (try date(2026, 12, 31, 22), try date(2027, 1, 1, 1), try date(2027, 1, 4, 22), try date(2027, 1, 5, 1)),
            (try date(2026, 5, 1, 9), try date(2026, 5, 1, 9), try date(2026, 5, 4, 15), try date(2026, 5, 4, 15)),
        ]
        for (start, end, newStart, newEnd) in moves {
            XCTAssertEqual(end.following(start, to: newStart, calendar: newYork), newEnd, "\(start) to \(newStart)")
        }
    }

    func testEndThatIsNotIncludedCannotBeChosen() throws {
        let (first, last) = (try date(2027, 1, 1, 0), try date(2027, 1, 2, 0))
        let before = last - 60
        XCTAssertTrue((first..<last).bounds.contains(before))
        XCTAssertFalse((first..<last).bounds.contains(last))
        XCTAssertEqual((first..<first).bounds, first...first)
        XCTAssertTrue((..<last).bounds.contains(before))
        XCTAssertFalse((..<last).bounds.contains(last))
        XCTAssertEqual((first...last).bounds, first...last)
        XCTAssertEqual((first...).bounds, first...Date.distantFuture)
        XCTAssertEqual((...last).bounds, Date.distantPast...last)
    }
}
