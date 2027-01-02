import SpecRecorderTesting
import XCTest

/// A tip on a button in the title bar, and one in a list, until somebody closes it.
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

    /// The list draws the card of a tip, and the tip fills it: iOS keeps 16 around what is in a tip, and a margin of the row
    /// would come on top of that. Once it is closed the page is as one that never had a tip:
    /// no empty card, and no room between the title and the first list.
    func testClosedTipLeavesNoRow() throws {
        try skipUnlessWanted("tip-inline", in: "Tip")
        let recorder = try ScreenRecorder("tip-inline-test", scene: "Tip/without"), app = recorder.app
        let title = app.staticTexts["借用中"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 20), app.debugDescription)
        pause(1)
        let without = title.frame, rows = app.cells.count
        try recorder.restart(scene: "Tip/inline")
        let tip = app.cells.containing(.any, identifier: "TipView").firstMatch
        XCTAssertTrue(tip.waitForExistence(timeout: 30), "There is no tip")
        pause(1)
        let action = tip.buttons["開啟提醒"].firstMatch.frame
        print("TIP in a list \(action), its card \(tip.frame), title below \(title.frame), without a tip \(without)")
        XCTAssertEqual(action.minX - tip.frame.minX, 16, accuracy: 0.5, "The card has a margin of its own")
        XCTAssertEqual(tip.frame.maxX - action.maxX, 16, accuracy: 0.5, "The card has a margin of its own")
        XCTAssertEqual(tip.frame.maxY - action.maxY, 16, accuracy: 0.5, "The card has a margin of its own")
        tip.buttons["關閉"].firstMatch.tap()
        XCTAssertTrue(tip.waitForNonExistence(timeout: 10), "The tip stays")
        pause(1)
        print("TIP closed, title \(title.frame)")
        XCTAssertEqual(app.cells.count, rows, app.debugDescription)
        XCTAssertEqual(title.frame.minY, without.minY, accuracy: 0.5, "There is still room for the tip")
    }
}
