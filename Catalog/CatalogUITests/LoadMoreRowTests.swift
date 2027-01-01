import SpecRecorderTesting
import XCTest

/// The last row loads one page each time people reach it, and can be tried again when that failed.
@MainActor
final class LoadMoreRowTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testRetryOfLastRow() throws {
        try skipUnlessWanted("loadmorerow-failed")
        let app = try ScreenRecorder("loadmorerow-failed-measured", scene: "LoadMoreRow/failed").app
        let retry = app.buttons["再試一次"].firstMatch
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(retry.frame.width, 43.9)
        XCTAssertGreaterThanOrEqual(retry.frame.height, 43.9)
        let words = app.staticTexts["無法載入更多"].firstMatch
        XCTAssertLessThan(words.frame.maxY, retry.frame.midY, "First what is wrong, then what can be done")
        for middle in [words.frame.midX, retry.frame.midX] {
            XCTAssertEqual(middle, app.window.frame.midX, accuracy: 0.5, "In the middle")
        }
        for _ in 0..<20 {
            wait(0.1)
            XCTAssertTrue(retry.exists, "It waits for somebody to try again")
        }
    }

    func testLoadsOnePageEachTime() throws {
        try skipUnlessWanted("loadmorerow-paging")
        let app = try ScreenRecorder("loadmorerow-paging-measured", scene: "LoadMoreRow/paging").app
        func list(_ shown: Int) -> XCUIElement { app.collectionViews["shown-\(shown)"] }
        XCTAssertTrue(list(20).waitForExistence(timeout: 10))
        wait(3)
        XCTAssertTrue(list(20).exists, "Nothing is loaded before people reach the last row")
        for shown in [40, 60, 80] {
            for _ in 0..<12 where !list(shown).exists { app.window.swipeUp() }
            XCTAssertTrue(list(shown).waitForExistence(timeout: 5), "The next page after the last row was reached")
            wait(3)
            XCTAssertTrue(list(shown).exists, "One page, not two")
        }
    }

    /// The row that loads leaves the screen and comes back before its page is there.
    func testLoadsPageOnceWhenRowComesBack() throws {
        try skipUnlessWanted("loadmorerow-slow")
        let app = try ScreenRecorder("loadmorerow-slow-measured", scene: "LoadMoreRow/slow").app
        func list(_ shown: Int) -> XCUIElement { app.collectionViews["shown-\(shown)"] }
        XCTAssertTrue(list(20).waitForExistence(timeout: 10))
        for _ in 0..<2 { app.window.swipeUp(velocity: .fast) }
        for _ in 0..<2 { app.window.swipeDown(velocity: .fast) }
        for _ in 0..<2 { app.window.swipeUp(velocity: .fast) }
        XCTAssertTrue(list(40).waitForExistence(timeout: 20), "The page comes")
        // As long as a second one would need.
        wait(10)
        XCTAssertTrue(list(40).exists, "One page, not two")
    }

    /// A page of two rows pushes nothing away, and nobody can scroll there.
    func testShortPagesLoadUntilTheLast() throws {
        try skipUnlessWanted("loadmorerow-short-pages")
        let app = try ScreenRecorder("loadmorerow-short-pages-measured", scene: "LoadMoreRow/short-pages").app
        XCTAssertTrue(app.collectionViews["shown-8"].waitForExistence(timeout: 20), app.debugDescription)
    }

    private func skipUnlessWanted(_ name: String) throws {
        let isWanted = try ScreenRecorder.isWanted(name, in: "LoadMoreRow")
        try XCTSkipUnless(isWanted, "This run does not record it")
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
    }
}
