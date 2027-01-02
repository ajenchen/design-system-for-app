import SpecRecorderTesting
import XCTest

/// The card beside its button on a wide screen: Sheet.spec.md.
@MainActor
final class SheetPopoverTests: XCTestCase {
    /// Its list needs no scrolling and leaves no empty room, with the usual text and with the largest.
    func testCardIsAsHighAsItsList() throws {
        continueAfterFailure = false
        let name = "sheet-popover"
        try skipUnlessWanted(name, in: "Sheet", devices: ["ipad", "duo"], iphone: false)
        let recorder = try ScreenRecorder("\(name)-measured", scene: "Sheet/popover"), app = recorder.app
        for isLargest in [false, true] {
            if isLargest { try recorder.restart(.largest) }
            let button = app.buttons["開放時間"].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
            button.tap()
            let last = app.staticTexts["週日"].firstMatch
            XCTAssertTrue(last.waitForExistence(timeout: 10), app.debugDescription)
            pause(1)
            let card = app.collectionViews.containing(.staticText, identifier: "週日").firstMatch
            let end = try XCTUnwrap(card.cells.allElementsBoundByIndex.map(\.frame.maxY).max())
            let below = card.frame.maxY - end
            print("CARD \(isLargest ? "largest" : "usual") \(card.frame), the last row ends \(below) above its end")
            // iOS leaves 20 below the last group of a list.
            XCTAssertGreaterThanOrEqual(below, 19, "The list scrolls, although there is room")
            XCTAssertLessThanOrEqual(below, 45, "There is empty room")
        }
    }
}
