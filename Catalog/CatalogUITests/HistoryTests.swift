import XCTest

/// The history in Safari: what happened last stands first, and each day is a section. `ChangeHistory` follows it.
///
///     Record now: system-screens-history on iphone
@MainActor
final class HistoryTests: XCTestCase {
    func testHistoryStartsWithTheNewest() throws {
        let safari = try SystemApp("history", "com.apple.mobilesafari")
        safari.open()
        for page in ["www.apple.com", "example.com"] {
            let address = safari.app.textFields.firstMatch
            XCTAssertTrue(address.waitForExistence(timeout: 10), "The field for an address")
            address.tap()
            safari.type("\(page)\n")
            safari.pause(12)
        }
        safari.shoot("page")
        safari.openNewTab()
        safari.tap("書籤")
        safari.shoot("bookmarks")
        safari.tap("瀏覽記錄")
        safari.shoot("list")
        print("recorded system-screens-history")
        let first = try XCTUnwrap(safari.row("apple.com")), second = try XCTUnwrap(safari.row("example.com"))
        XCTAssertLessThan(second.frame.minY, first.frame.minY, "The page that was opened last stands above the other")
    }
}
