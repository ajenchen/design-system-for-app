import XCTest

/// What Reminders and Calendar do with a date near today, with a start and an end, and with several days of the week.
/// `DatePicker`, `RelativeDatePicker`, `Picker` and `Toggle` follow them.
///
///     Record now: system-screens-dates on iphone
@MainActor
final class SystemDateTests: XCTestCase {
    /// Near today Reminders says the word instead of the date.
    func testRemindersNamesNearDays() throws {
        let reminders = try open("reminders")
        reminders.tap("新增提醒事項", "新的提醒事項")
        reminders.type("歸還投影機")
        reminders.tap("編輯詳細資訊", "詳細資訊", "資訊")
        reminders.shoot("reminder-details")
        let row = reminders.app.switches.matching(NSPredicate(format: "label BEGINSWITH '日期'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The details have a switch for the date")
        let control = row.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        control.tap()
        reminders.pause(1.5)
        // The first date brings a page about notifications.
        reminders.tap("繼續", isNeeded: false)
        for (days, word) in [(0, "今天"), (1, "明天"), (-1, "昨天")] {
            if days != 0 { choose(days, in: reminders) }
            reminders.shoot("reminder-day-\(word == "今天" ? "today" : word == "明天" ? "tomorrow" : "yesterday")")
            XCTAssertTrue(says(word, in: reminders.app), "The row says \(word): \(row.label)")
        }
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        reminders.pause(1)
        reminders.shoot("reminder-name-tapped")
        control.tap()
        reminders.pause(1)
        reminders.shoot("reminder-off")
        print("recorded system-screens-dates")
    }

    /// A new start takes the end along, so the event stays as long as it was.
    func testCalendarMovesTheEnd() throws {
        let calendar = try open("mobilecal")
        calendar.tap("add-plus-button", "加入", "加入行程", "新增行程")
        calendar.pause(1)
        let start = calendar.app.buttons.matching(identifier: "start-date-picker-cell").firstMatch
        let end = calendar.app.buttons.matching(identifier: "end-date-picker-cell").firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5) && end.exists, "A new event has a start and an end")
        let days = try daysBetween(start, end)
        let first = start.label
        start.tap()
        calendar.pause(1)
        choose(2, in: calendar)
        calendar.shoot("calendar-start-moved")
        XCTAssertNotEqual(start.label, first)
        XCTAssertEqual(try daysBetween(start, end), days, "from \(start.label) to \(end.label)")
        end.tap()
        calendar.pause(1)
        choose(0, in: calendar)
        calendar.shoot("calendar-end-before-start")
        // Last, because Calendar never comes to rest while its menu is open.
        for (page, name) in [("repeat", "repeat-cell"), ("alert", "alert-cell")] {
            if page == "alert" { calendar.app.window.swipeUp() }
            calendar.app.buttons.matching(identifier: name).firstMatch.tap()
            calendar.pause(1)
            calendar.shoot("calendar-\(page)")
            calendar.tap("永不", "無", isNeeded: false)
        }
        // The end is still before the start.
        calendar.tap("add-button", "完成")
        calendar.shoot("calendar-end-refused", isQuestion: true)
        print("recorded system-screens-dates")
    }

    /// 「重複」 › 「自訂」: a wheel with a number and a unit, and days of the week of which several can be chosen.
    func testCalendarRepeatsOnSeveralDays() throws {
        let calendar = try open("mobilecal")
        calendar.tap("add-plus-button", "加入", "加入行程", "新增行程")
        calendar.pause(1)
        calendar.app.buttons.matching(identifier: "repeat-cell").firstMatch.tap()
        calendar.pause(1)
        calendar.tap("自訂")
        calendar.shoot("calendar-custom")
        calendar.tap("頻率")
        calendar.shoot("calendar-custom-frequency")
        let wheels = calendar.app.pickerWheels
        if wheels.firstMatch.exists { wheels.firstMatch.adjust(toPickerWheelValue: "每週") } else { calendar.tap("每週") }
        calendar.pause(1)
        calendar.tap("每")
        calendar.shoot("calendar-custom-every")
        print("SYSTEM wheels: \(wheels.allElementsBoundByIndex.map { String(describing: $0.value) })")
        let isNumber = NSPredicate(format: "value MATCHES '.*[0-9].*'")
        if let number = wheels.matching(isNumber).allElementsBoundByIndex.first {
            print("SYSTEM highest number: \(highestValue(of: number))")
            calendar.shoot("calendar-custom-highest")
        }
        for day in ["星期三", "星期六"] { calendar.tapBelow(day) }
        calendar.shoot("calendar-custom-days")
        print("recorded system-screens-dates")
    }

    /// 「結束重複」: a menu, and below it the date that one of its choices needs.
    func testCalendarEndsTheRepeat() throws {
        let calendar = try open("mobilecal")
        calendar.tap("add-plus-button", "加入", "加入行程", "新增行程")
        calendar.pause(1)
        calendar.app.buttons.matching(identifier: "repeat-cell").firstMatch.tap()
        calendar.pause(1)
        calendar.tap("每週")
        calendar.app.buttons.matching(identifier: "end-repeat-cell").firstMatch.tap()
        calendar.pause(1)
        calendar.shoot("calendar-end-menu")
        calendar.tap("於日期", "在日期", "日期", "結束日期")
        calendar.shoot("calendar-end-date")
        print("recorded system-screens-dates")
    }

    /// Turns the wheel until it does not go on.
    private func highestValue(of wheel: XCUIElement) -> String {
        var value = ""
        for _ in 0..<80 {
            wheel.swipeUp(velocity: .fast)
            let next = wheel.value as? String ?? ""
            if next == value { break }
            value = next
        }
        return value
    }

    private func open(_ bundle: String) throws -> SystemApp {
        let app = try SystemApp("dates", "com.apple." + bundle)
        continueAfterFailure = true
        app.open()
        return app
    }

    /// Whether something on the page is this word, or the row of the date ends with it.
    private func says(_ word: String, in app: XCUIApplication) -> Bool {
        let format = "label == %@ OR value == %@ OR (label BEGINSWITH '日期' AND label CONTAINS %@)"
        return app.descendants(matching: .any).matching(NSPredicate(format: format, word, word, word)).firstMatch.exists
    }

    private func daysBetween(_ start: XCUIElement, _ end: XCUIElement) throws -> Int? {
        let format = Date.ParseStrategy(
            format: "\(year: .defaultDigits)年\(month: .defaultDigits)月\(day: .defaultDigits)日",
            locale: Locale(identifier: "zh_TW"), timeZone: .current
        )
        let days = try [start, end].map { try Date($0.label, strategy: format) }
        return Calendar.current.dateComponents([.day], from: days[0], to: days[1]).day
    }

    /// Taps a day of the calendar that is open. So many days from today, at most in the month beside this one.
    private func choose(_ days: Int, in system: SystemApp) {
        let format = Date.FormatStyle.dateTime.month().day().locale(Locale(identifier: "zh_TW"))
        let name = Date(timeIntervalSinceNow: 86_400 * TimeInterval(days)).formatted(format)
        // The page behind the sheet can have a button for the same day.
        let day = {
            system.app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).allElementsBoundByIndex
                .first { $0.isHittable }
        }
        for month in ["Next", "Previous", "Previous"] where day() == nil {
            system.app.buttons["DatePicker.\(month)Month"].firstMatch.tap()
            system.pause(1)
        }
        guard let button = day() else {
            system.shoot("without-day")
            return XCTFail("The calendar has no \(name)")
        }
        button.tap()
        system.pause(1.5)
    }
}
