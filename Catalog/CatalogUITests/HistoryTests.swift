import XCTest

/// The history in Safari: what happened last stands first, and each day is a section. `ChangeHistory` follows it.
///
///     Record now: system-screens-history on iphone
@MainActor
final class HistoryTests: XCTestCase {
    func testHistoryStartsWithTheNewest() throws {
        let safari = try SystemApp("history", "com.apple.mobilesafari")
        safari.open()
        for page in ["www.apple.com", "support.apple.com"] {
            let address = safari.app.textFields.firstMatch
            XCTAssertTrue(address.waitForExistence(timeout: 10), "The field for an address")
            address.tap()
            safari.type("\(page)\n")
            safari.pause(12)
        }
        safari.shoot("page")
        // The bookmarks and the history are in one sheet, behind the button at the end of the bar at the bottom.
        safari.tap("更多", "MoreMenuButton", "More", isNeeded: false)
        safari.shoot("more")
        safari.tap("書籤", "BookmarksButton", "所有書籤", "Bookmarks", isNeeded: false)
        safari.shoot("bookmarks")
        safari.tap("瀏覽記錄", "瀏覽紀錄", "History", isNeeded: false)
        safari.shoot("list")
        print("recorded system-screens-history")
        let first = try XCTUnwrap(safari.row("www.apple.com")), second = try XCTUnwrap(safari.row("support.apple.com"))
        XCTAssertLessThan(second.frame.minY, first.frame.minY, "The page that was opened last stands above the other")
    }
}
