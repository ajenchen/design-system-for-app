import SpecRecorderTesting
import XCTest

@MainActor
final class RatingTests: XCTestCase {
    /// As in the window in which iOS asks for a rating of the app: five buttons, each with a name of its own.
    func testStarsAreButtonsWithNames() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("rating-ios", in: "Rating"), "This run does not record it")
        let recorder = try ScreenRecorder("rating-names-test", scene: "Rating/ios")
        let theirs = recorder.app.buttons.matching(NSPredicate(format: "label CONTAINS 'star' OR label CONTAINS '星'"))
        XCTAssertTrue(theirs.firstMatch.waitForExistence(timeout: 30), "iOS does not ask")
        print("RATING iOS \(theirs.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(theirs.count, 5)
        recorder.app.answerRatingWindow()

        try recorder.restart(scene: "Rating/give")
        let ours = recorder.app.buttons.matching(NSPredicate(format: "label ENDSWITH '顆星'"))
        XCTAssertTrue(ours.firstMatch.waitForExistence(timeout: 10))
        let first = ours.allElementsBoundByIndex.prefix(5).map(\.label)
        XCTAssertEqual(first, ["1顆星", "2顆星", "3顆星", "4顆星", "5顆星"])
        XCTAssertGreaterThanOrEqual(ours.firstMatch.frame.width, 43.9)
        XCTAssertGreaterThanOrEqual(ours.firstMatch.frame.height, 43.9)
        let name = recorder.app.staticTexts["器材狀況"]
        XCTAssertEqual(name.frame.midY, ours.firstMatch.frame.midY, accuracy: 1, "Not in the middle of one row")
    }

    func testRatingCanBeTakenBack() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("rating-taking-back", in: "Rating"), "This run does not record it")
        let app = try ScreenRecorder("rating-taking-back-test", scene: "Rating/give").app
        let name = app.staticTexts["整體滿意度"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        let stars = app.buttons.matching(NSPredicate(format: "label ENDSWITH '顆星'"))
        func given() -> Int { stars.allElementsBoundByIndex.filter(\.isSelected).count }
        let before = given()
        name.press(forDuration: 1)
        let remove = app.buttons["移除評分"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "Holding it offers to take it back")
        remove.tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 5))
        XCTAssertEqual(before - given(), 4, "All four stars are gone")
    }
}
