import SpecRecorderTesting
import XCTest

/// Pages that a row of segments switches: SegmentedControl.spec.md.
@MainActor
final class SegmentPagesTests: XCTestCase {
    /// Somebody has scrolled down and goes to another page. Its newest entry, the first one, is there to see.
    func testAnotherPageBeginsAtItsTop() throws {
        continueAfterFailure = false
        let isWanted = try ScreenRecorder.isWanted("segmentedcontrol-views", in: "SegmentedControl")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("segmentedcontrol-views-switched", scene: "SegmentedControl/views").app
        let place = app.staticTexts["攝影棚"].firstMatch
        XCTAssertTrue(place.waitForExistence(timeout: 20), app.debugDescription)
        app.swipeUp()
        XCTAssertFalse(place.exists && place.isHittable, "The page has not moved")
        app.segment("紀錄").tap()
        let first = app.cells.containing(NSPredicate(format: "label == %@", "2027/3/1")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5) && first.isHittable, "The first entry is above the screen")
        XCTAssertLessThan(first.frame.midY, app.windows.firstMatch.frame.height / 2, "It is not at the top")
    }
}
