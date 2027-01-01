import SpecRecorderTesting
import XCTest

/// A sheet that leads to more pages of its own: Sheet.spec.md.
@MainActor
final class SheetPagesTests: XCTestCase {
    private var app: XCUIApplication!
    private var bar: XCUIElement { app.navigationBars["一起借的人"].firstMatch }

    /// The first thing that somebody fills in is on the second page, where the page with the cancel button is not on the
    /// screen. Nothing of it goes without a question.
    func testLaterPageAsks() throws {
        try openSecondPage("sheet-next-page-pulled")
        choose("許家禾")
        app.back.tap()
        // The row is one thing. What it says of the value is part of its name, or stands beside it.
        let isNobody = NSPredicate(format: "label ENDSWITH '未設定' OR value == '未設定'")
        let nobody = app.descendants(matching: .any).matching(isNobody)
        XCTAssertTrue(nobody.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        goToSecondPage()
        choose("林以澄")

        let discard = app.buttons["捨棄所作更動"].firstMatch
        app.pullDown(bar)
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "Nothing asks when the second page is pulled down")
        XCTAssertTrue(app.staticTexts["確定要捨棄這次借用嗎？"].exists, "It is not the question of this sheet")
        app.closeQuestion()
        XCTAssertTrue(bar.isHittable, "What was chosen is gone")
        app.pullDown(bar)
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "It asks only once")
        discard.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "The sheet is still there")
    }

    /// Without anything filled in the sheet goes, from the second page as well.
    func testLaterPageWithoutChangesCloses() throws {
        try openSecondPage("sheet-next-page-unchanged")
        choose("許家禾")
        app.pullDown(bar)
        XCTAssertFalse(bar.exists, "The sheet stays although nothing would be lost")
    }

    private func openSecondPage(_ name: String) throws {
        continueAfterFailure = false
        let isWanted = try ScreenRecorder.isWanted("sheet-next-page", in: "Sheet", devices: ["ipad", "duo", "duo-folded"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        app = try ScreenRecorder(name, scene: "Sheet/next-page").app
        goToSecondPage()
    }

    private func goToSecondPage() {
        let link = app.staticTexts["一起借的人"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 20), app.debugDescription)
        link.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 10), app.debugDescription)
    }

    /// Or no longer, whoever is chosen already.
    private func choose(_ name: String) {
        let person = app.staticTexts[name].firstMatch
        XCTAssertTrue(person.waitForExistence(timeout: 10), app.debugDescription)
        person.tap()
    }
}
