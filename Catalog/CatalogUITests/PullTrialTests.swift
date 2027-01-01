import SpecRecorderTesting
import XCTest

/// Temporary, see `PullTrial`: pulls at the title bar, and where the sheet is still open at the list.
@MainActor
final class PullTrialTests: XCTestCase {
    func testWhatAPullMoves() throws {
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted("sheet-next-page", in: "Sheet"), "This run does not record it")
        let scenes = [
            "Sheet/trial-first", "Sheet/trial-rising", "Sheet/trial-plain", "Sheet/trial-people", "Sheet/trial-changed",
        ]
        for scene in scenes {
            let way = String(scene.dropFirst("Sheet/trial-".count))
            let app = try ScreenRecorder("sheet-pull-trial-\(way)", scene: scene).app
            if way != "first", way != "rising" {
                let link = app.staticTexts["打開"].firstMatch
                XCTAssertTrue(link.waitForExistence(timeout: 10), way)
                link.tap()
            }
            let bar = app.navigationBars[way == "first" ? "第一頁" : "第二頁"].firstMatch
            guard bar.waitForExistence(timeout: 10) else {
                XCTFail("\(way): \(app.debugDescription)")
                continue
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
            say("\(way), before", bar, app)
            app.pullDown(bar)
            say("\(way), by the bar", bar, app)
            app.closeQuestion()
            guard bar.exists else { continue }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
            say("\(way), by the list", bar, app)
        }
    }

    private func say(_ when: String, _ bar: XCUIElement, _ app: XCUIApplication) {
        let report = app.staticTexts["pull-report"].firstMatch
        let asks = app.buttons["捨棄所作更動"].firstMatch.exists
        print("TRIAL pull \(when): open \(bar.exists); question \(asks); \(report.exists ? report.label : "no report")")
    }
}
