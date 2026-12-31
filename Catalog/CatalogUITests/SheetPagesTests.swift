import SpecRecorderTesting
import XCTest

/// A sheet that leads to more pages of its own: Sheet.spec.md.
@MainActor
final class SheetPagesTests: XCTestCase {
    /// The first thing that somebody fills in is on the second page, where the page with the cancel button is not on the
    /// screen. Nothing of it goes without a question.
    func testLaterPageAsks() throws {
        continueAfterFailure = false
        let isWanted = try ScreenRecorder.isWanted("sheet-next-page", in: "Sheet", devices: ["ipad", "duo", "duo-folded"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("sheet-next-page-pulled", scene: "Sheet/next-page").app
        let bar = app.navigationBars["一起借的人"].firstMatch
        let discard = app.buttons["捨棄所作更動"].firstMatch
        let person = app.staticTexts["許家禾"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(person.waitForExistence(timeout: 10), app.debugDescription)
        person.tap()

        app.pullDown(bar)
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "Nothing asks when the second page is pulled down")
        XCTAssertTrue(app.staticTexts["確定要捨棄這次借用嗎？"].exists, "It is not the question of this sheet")
        app.closeQuestion()
        XCTAssertTrue(bar.isHittable, "What was chosen is gone")

        app.back.tap()
        let chosen = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "許家禾")).firstMatch
        XCTAssertTrue(chosen.waitForExistence(timeout: 5), "The first page does not know who was chosen")
        chosen.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        app.pullDown(bar)
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "It asks only once")
        discard.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "The sheet is still there")
    }

    /// Without anything filled in the sheet goes, from the second page as well.
    func testLaterPageWithoutChangesCloses() throws {
        let isWanted = try ScreenRecorder.isWanted("sheet-next-page", in: "Sheet")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("sheet-next-page-unchanged", scene: "Sheet/next-page").app
        let bar = app.navigationBars["一起借的人"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 20), app.debugDescription)
        app.pullDown(bar)
        XCTAssertFalse(bar.exists, "The sheet stays although nothing would be lost")
    }
}
