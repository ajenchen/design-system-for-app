@testable import AppDesignSystem
import SwiftUI
import XCTest

/// A day and a time are those of the page, wherever the iPhone is.
final class DayTextTests: XCTestCase {
    private func calendar(_ zone: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
        return calendar
    }

    /// Half past ten in the morning in London is the 10th in Honolulu and the 11th on Kiritimati, 24 hours later. So
    /// one of the two fails when the time zone of the iPhone is used, whichever that is.
    func testDayOfAnotherTimeZone() throws {
        let moment = try Date("2026-03-10T10:30:00Z", strategy: .iso8601)
        for form in [Date.FormatStyle.DateStyle.long, .abbreviated, .numeric] {
            for withTime in [false, true] {
                for (zone, day, other) in [("Pacific/Honolulu", "10", "11"), ("Pacific/Kiritimati", "11", "10")] {
                    let text = moment.dayText(form, withTime: withTime, calendar: try calendar(zone))
                    XCTAssertTrue(text.contains(day) && !text.contains(other), "\(zone): \(text)")
                    XCTAssertTrue(text.contains("2026"), text)
                }
            }
        }
    }

    /// An hour that begins before midnight in Honolulu is one day in London, and two in Honolulu.
    func testYesterdayOfAnotherTimeZone() throws {
        let (before, after) = (
            try Date("2026-03-10T09:30:00Z", strategy: .iso8601), try Date("2026-03-10T10:30:00Z", strategy: .iso8601)
        )
        let (london, honolulu) = (try calendar("Europe/London"), try calendar("Pacific/Honolulu"))
        let today = after.dayText(today: after, calendar: london)
        XCTAssertEqual(before.dayText(today: after, calendar: london), today)
        XCTAssertEqual(after.dayText(today: after, calendar: honolulu), today)
        let yesterday = before.dayText(today: after, calendar: honolulu)
        XCTAssertNotEqual(yesterday, today)
        XCTAssertFalse(yesterday.contains("2026"), "「昨天」 has no date: \(yesterday)")
    }

    func testTimeOfAnotherTimeZone() throws {
        let moment = try Date("2026-03-10T10:20:00Z", strategy: .iso8601)
        let (london, kolkata) = (try calendar("Europe/London"), try calendar("Asia/Kolkata"))
        XCTAssertTrue(moment.timeText(calendar: london).contains("10:20"))
        XCTAssertTrue(moment.timeText(calendar: kolkata).contains("50"))
    }

    /// iOS has one value for the time zone and another inside the calendar. The first one counts.
    func testTimeZoneOfThePage() throws {
        var values = EnvironmentValues()
        values.calendar = try calendar("Pacific/Honolulu")
        values.timeZone = try XCTUnwrap(TimeZone(identifier: "Pacific/Kiritimati"))
        XCTAssertEqual(values.pageCalendar.timeZone, values.timeZone)
    }
}
