import SpecRecorderTesting
import XCTest

/// A tip on a button in the title bar, and a page whose tip somebody has closed.
@MainActor
final class TipTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Without a word from iOS no tip comes when the button is written with `systemImage:`.
    func testTipPointsAtTitleBarButton() throws {
        try skipUnlessWanted("tip-title-bar", in: "Tip", devices: ["ipad", "duo"])
        let app = try ScreenRecorder("tip-title-bar-test", scene: "Tip/title-bar").app
        let tip = app.popovers.firstMatch, button = app.buttons["選取件地點"].firstMatch
        XCTAssertTrue(tip.waitForExistence(timeout: 30), "There is no tip")
        pause(1)
        let place = tip.frame.insetBy(dx: -1, dy: -1)
        XCTAssertTrue(place.intersects(button.frame), "\(tip.frame) points at something else than \(button.frame)")
        XCTAssertTrue(app.window.frame.insetBy(dx: -1, dy: -1).contains(tip.frame), "\(tip.frame) is not all on the screen")
    }

    /// The tip is a row without a card, so nobody would see what an empty row is there for.
    func testClosedTipLeavesNoRow() throws {
        try skipUnlessWanted("tip-inline", in: "Tip")
        let app = try ScreenRecorder("tip-inline-test", scene: "Tip/inline").app
        let tip = app.cells.containing(.any, identifier: "TipView").firstMatch
        XCTAssertTrue(tip.waitForExistence(timeout: 30), "There is no tip")
        let place = tip.frame, rows = app.cells.count
        tip.buttons["關閉"].firstMatch.tap()
        XCTAssertTrue(tip.waitForNonExistence(timeout: 10), "The tip stays")
        pause(1)
        XCTAssertEqual(app.cells.count, rows - 1, app.debugDescription)
        XCTAssertLessThan(app.staticTexts["借用中"].firstMatch.frame.minY, place.midY, "There is still room for the tip")
    }
}
