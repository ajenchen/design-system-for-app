import SpecRecorderTesting
import XCTest

/// What is wrong in iOS and no picture can show.
@MainActor
final class IOSFaultTests: XCTestCase {
    /// `Slider` with `enabledBounds` ends the app. When Apple has repaired it, the expected failure does not come and
    /// this test fails: then the warning in Slider.spec.md goes.
    func testSliderWithBounds() throws {
        try XCTSkipUnless(
            ScreenRecorder.isWanted("iosfaults-slider-bounds", in: "IOSFaults"), "This run does not record it"
        )
        let recorder = try ScreenRecorder("iosfaults-slider-bounds-test", scene: "IOSFaults/slider-bounds")
        let button = recorder.app.buttons["只能選到12歲"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTExpectFailure("iOS closes the app")
        button.tap()
        XCTAssertTrue(recorder.app.sliders.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(recorder.app.state, .runningForeground)
    }

    /// A button of Apple that was made in light stays black when its page turns dark, and nobody sees it there. When
    /// Apple has repaired it, the expected failure does not come and this test fails: then `.id(colorScheme)` goes.
    func testAppleButtonInDark() throws {
        let name = "iosfaults-apple-button"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "IOSFaults"), "This run does not record it")
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-measured", scene: "IOSFaults/apple-button\(page)")
            try recorder.restart(.dark)
            let button = recorder.app.buttons.matching(NSPredicate(format: "label CONTAINS 'Apple'")).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), recorder.app.debugDescription)
            let picture = try Picture(recorder), frame = button.frame
            let above = CGRect(x: frame.minX, y: frame.minY - 20, width: 20, height: 10)
            XCTAssertTrue(picture.isDark(in: above), "The page has not turned dark")
            // Half page and half button, without its words.
            let edge = CGRect(x: frame.minX - 10, y: frame.midY - 5, width: 20, height: 10)
            let isSeen = { XCTAssertGreaterThan(picture.contrast(in: edge), 3, "Nobody sees the button") }
            if page.isEmpty { XCTExpectFailure("iOS leaves it black", failingBlock: isSeen) } else { isSeen() }
        }
    }

    /// Can people read the last row of a list that is a little too long for the screen? When Apple has repaired it, the
    /// expected failure does not come and this test fails: then what `BarAboveList` adds below the last row goes.
    func testListComesBack() throws {
        let name = "iosfaults-list-comes-back"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "IOSFaults"), "This run does not record it")
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-walk", scene: "IOSFaults/list-comes-back\(page)")
            let app = recorder.app
            XCTAssertTrue(app.staticTexts["借出前先檢查一次"].firstMatch.waitForExistence(timeout: 10))
            try recorder.shoot("start")
            let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.75))
            let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
            try recorder.shoot("end")
            // The glass of the search field begins 20 above it.
            let free = app.searchFields.firstMatch.frame.minY - 20
            let last = app.cells.containing(.staticText, identifier: "最後一列").firstMatch.frame.maxY
            let isRead = { XCTAssertLessThanOrEqual(last, free + 1, "Nobody can read the last row") }
            if page.isEmpty { XCTExpectFailure("iOS lets the list come back", failingBlock: isRead) } else { isRead() }
            try recorder.finish()
        }
    }
}
