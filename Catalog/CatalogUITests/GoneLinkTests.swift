import XCTest

/// What Shortcuts says when a link leads to something that is gone. Team work follows it for an item that is gone.
///
///     Record now: system-screens-gone on iphone
@MainActor
final class GoneLinkTests: XCTestCase {
    /// One link from the web, and one that names the shortcut.
    func testLinkToWhatIsGone() throws {
        let shortcuts = try SystemApp.start("gone", "shortcuts", self)
        shortcuts.app.open(try XCTUnwrap(URL(string: "https://www.icloud.com/shortcuts/0a1b2c3d4e5f60718293a4b5c6d7e8f9")))
        shortcuts.pause(8)
        shortcuts.shoot("link")
        shortcuts.app.open(try XCTUnwrap(URL(string: "shortcuts://open-shortcut?name=observation")))
        shortcuts.pause(4)
        shortcuts.shoot("name", isQuestion: true)
        shortcuts.tap("好", isNeeded: false)
        print("recorded system-screens-gone")
    }
}
