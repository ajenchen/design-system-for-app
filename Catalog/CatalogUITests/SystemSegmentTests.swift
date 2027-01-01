import XCTest

/// Where Apple's own apps have a segmented control: in the place of the title and always there, or below the title and
/// scrolled away with the page. `SegmentedControl` follows it.
///
///     Record now: system-screens-segments on iphone
@MainActor
final class SystemSegmentTests: XCTestCase {
    func testSegmentsOfCalendar() throws {
        let calendar = try SystemApp.start("segments", "mobilecal", self)
        calendar.tap("收件匣", "收件匣，0個項目", "inbox-button")
        calendar.shoot("calendar-inbox")
        calendar.open()
        calendar.tap("add-button", "加入", "新增")
        calendar.shoot("calendar-new")
        calendar.tap("提醒事項", isNeeded: false)
        calendar.app.window.swipeUp(velocity: .slow)
        calendar.pause(1)
        calendar.shoot("calendar-new-scrolled")
        print("recorded system-screens-segments")
    }

    func testSegmentsOfSafari() throws {
        let safari = try SystemApp.start("segments", "mobilesafari", self)
        safari.tap("更多", "更多選單", "MoreMenuButton", "顯示更多")
        safari.shoot("safari-menu")
        safari.tap("書籤", "所有書籤", "BookmarksButton")
        safari.shoot("safari-bookmarks")
        safari.app.window.swipeUp(velocity: .slow)
        safari.pause(1)
        safari.shoot("safari-bookmarks-scrolled")
        print("recorded system-screens-segments")
    }

    func testSegmentsOfHealth() throws {
        let health = try SystemApp.start("segments", "Health", self)
        for _ in 1...6 {
            guard health.tap("下一步", "跳過", "略過", "完成", "Next", "Skip", "Done", isNeeded: false) else { break }
        }
        health.app.open(try XCTUnwrap(URL(string: "x-apple-health://SampleType/HKQuantityTypeIdentifierStepCount")))
        health.pause(3)
        health.shoot("health-steps")
        health.app.window.swipeUp(velocity: .slow)
        health.pause(1)
        health.shoot("health-steps-scrolled")
        print("recorded system-screens-segments")
    }
}
