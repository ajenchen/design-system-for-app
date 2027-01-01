import SpecRecorderTesting
import XCTest

/// A date that may be missing behaves as in Reminders, a start and an end as in Calendar. What those two do is in
/// `SystemDateTests`. Rules: DatePicker.spec.md, RelativeDatePicker.spec.md.
@MainActor
final class DatePickerTests: XCTestCase {
    func testDateThatMayBeMissing() throws {
        let isWanted = try ScreenRecorder.isWanted("datepicker-optional", in: "DatePicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("datepicker-optional-test", scene: "DatePicker/optional").app
        let row = app.switches["due"].firstMatch
        let nextMonth = app.buttons["DatePicker.NextMonth"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertFalse(nextMonth.exists, "The calendar is closed at first")

        let name = row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        name.tap()
        XCTAssertTrue(nextMonth.waitForExistence(timeout: 5), "The name opens the calendar")
        XCTAssertEqual(row.value as? String, "1")
        name.tap()
        XCTAssertTrue(nextMonth.waitForNonExistence(timeout: 5), "and closes it")

        let control = row.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.5))
        control.tap()
        expect(row, "value == '0'")
        XCTAssertFalse(nextMonth.exists)
        control.tap()
        expect(row, "value == '1'")
        XCTAssertTrue(nextMonth.waitForExistence(timeout: 5), "The switch opens the calendar")
        XCTAssertTrue(row.label.contains("今天"), "It starts with today: \(row.label)")
    }

    /// Rows that begin at the top, with a name of several lines: the date stays below it and inside its card.
    func testDatesStayInTheirRows() throws {
        let isWanted = try ScreenRecorder.isWanted("datepicker-longest", in: "DatePicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("datepicker-longest-test", scene: "DatePicker/longest")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look == .largest { try recorder.restart(.largest) }
            let app = recorder.app
            let row = app.cells.containing(.datePicker, identifier: nil).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
            let name = row.staticTexts["二樓陶藝教室週末進階拉坏工作坊的報名截止時間"].firstMatch.frame
            let date = row.datePickers.firstMatch.frame
            XCTAssertGreaterThanOrEqual(date.minY, name.maxY, "\(look)")
            XCTAssertEqual(row.frame.maxY - date.maxY, name.minY - row.frame.minY, accuracy: 1, "\(look)")
        }
    }

    /// The start moves by ten days, so the end does too.
    func testEndMovesWithStart() throws {
        let isWanted = try ScreenRecorder.isWanted("datepicker-range", in: "DatePicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("datepicker-range-test", scene: "DatePicker/range").app
        XCTAssertEqual(dates(app), ["2027年3月10日", "2027年3月13日"])
        choose("3月20日", for: 0, in: app)
        XCTAssertEqual(dates(app), ["2027年3月20日", "2027年3月23日"])
        XCTAssertFalse(isOffered("3月19日", for: 1, in: app), "The end cannot be before the start")
    }

    /// The two dates of a filter move by the same rule.
    func testEndOfFilterMovesWithStart() throws {
        let isWanted = try ScreenRecorder.isWanted("relativedatepicker-range", in: "RelativeDatePicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("relativedatepicker-range-test", scene: "RelativeDatePicker/range").app
        XCTAssertEqual(dates(app), ["2027年3月2日", "2027年3月10日"])
        choose("3月20日", for: 0, in: app)
        XCTAssertEqual(dates(app), ["2027年3月20日", "2027年3月28日"])
        XCTAssertFalse(isOffered("3月19日", for: 1, in: app), "The end cannot be before the start")
    }

    /// Another way to compare is no other day.
    func testDateStaysWhenTheComparisonChanges() throws {
        let isWanted = try ScreenRecorder.isWanted("relativedatepicker-before", in: "RelativeDatePicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("relativedatepicker-before-test", scene: "RelativeDatePicker/before").app
        choose("3月20日", for: 0, in: app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "歸還日")).firstMatch.tap()
        let after = app.buttons["晚於日期"].firstMatch
        XCTAssertTrue(after.waitForExistence(timeout: 5), app.debugDescription)
        after.tap()
        XCTAssertTrue(after.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.datePickers.firstMatch.buttons.firstMatch.value as? String, "2027年3月20日")
    }

    /// Every column of the wheel changes the filter, and what was chosen in the others stays.
    func testRelativeRange() throws {
        let isWanted = try ScreenRecorder.isWanted("relativedatepicker-relative", in: "RelativeDatePicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("relativedatepicker-relative-test", scene: "RelativeDatePicker/relative").app
        let wheels = app.pickerWheels, range = app.buttons["RelativeDatePicker.range"].firstMatch
        XCTAssertTrue(range.waitForExistence(timeout: 10))
        XCTAssertEqual(wheels.count, 0, "The wheel is closed until people ask for it")
        range.tap()
        XCTAssertTrue(wheels.element(boundBy: 2).waitForExistence(timeout: 10), "There are three columns")
        let values = { (0...2).map { wheels.element(boundBy: $0).value as? String } }
        XCTAssertEqual(values(), ["過去", "2", "個月"])
        wheels.element(boundBy: 0).adjust(toPickerWheelValue: "未來")
        XCTAssertEqual(values(), ["未來", "2", "個月"])
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: "10")
        wheels.element(boundBy: 2).adjust(toPickerWheelValue: "天")
        XCTAssertEqual(values(), ["未來", "10", "天"])
        XCTAssertTrue(range.label.contains("未來10天"), range.label)
        range.tap()
        XCTAssertTrue(wheels.firstMatch.waitForNonExistence(timeout: 5))
    }

    /// The first two dates on the page.
    private func dates(_ app: XCUIApplication) -> [String?] {
        XCTAssertTrue(app.datePickers.element(boundBy: 1).waitForExistence(timeout: 10), "There are two dates")
        return [0, 1].map { app.datePickers.element(boundBy: $0).buttons.firstMatch.value as? String }
    }

    private func choose(_ day: String, for row: Int, in app: XCUIApplication) {
        self.day(day, for: row, in: app).tap()
        // The calendar stays open after a choice. A tap beside it closes it.
        app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        XCTAssertTrue(app.buttons["DatePicker.NextMonth"].firstMatch.waitForNonExistence(timeout: 5))
    }

    private func isOffered(_ day: String, for row: Int, in app: XCUIApplication) -> Bool {
        self.day(day, for: row, in: app).isEnabled
    }

    /// Opens the calendar of a row and finds a day in it.
    private func day(_ day: String, for row: Int, in app: XCUIApplication) -> XCUIElement {
        app.datePickers.element(boundBy: row).buttons.firstMatch.tap()
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", day)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "The calendar has \(day)")
        return button
    }

    private func expect(_ element: XCUIElement, _ condition: String) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: condition), object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, condition)
    }
}
