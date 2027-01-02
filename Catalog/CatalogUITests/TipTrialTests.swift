import SpecRecorderTesting
import XCTest

/// Temporary: TipTrial.
@MainActor
final class TipTrialTests: XCTestCase {
    private let ways = ["image", "outside", "inside", "own", "system", "plain"]

    func testTipTrial() throws {
        let name = "tip-trial"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, devices: ["ipad", "duo"]), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "Tip/trial-bar-plain"), app = recorder.app
        let button = app.buttons["選取件地點"].firstMatch
        let tip = app.staticTexts["只看附近的器材"].firstMatch
        for way in ways {
            try recorder.restart(scene: "Tip/trial-bar-\(way)")
            XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
            let isThere = tip.waitForExistence(timeout: 8)
            print("TRIAL bar-\(way): tip \(isThere ? "\(tip.frame)" : "none"), button \(button.frame)")
            try recorder.shoot("bar-\(way)")
        }
        for way in ways {
            try recorder.restart(scene: "Tip/trial-full-\(way)")
            let more = app.buttons["更多"].firstMatch
            guard more.waitForExistence(timeout: 20) else {
                print("TRIAL full-\(way): no 更多, \(app.navigationBars.buttons.allElementsBoundByIndex.map(\.label))")
                continue
            }
            // A tip that is open takes the first tap.
            if tip.waitForExistence(timeout: 3) {
                print("TRIAL full-\(way): the tip is at \(tip.frame)")
                app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
                _ = tip.waitForNonExistence(timeout: 5)
            }
            let before = Set(app.buttons.allElementsBoundByIndex.map(\.label))
            more.tap()
            pause(1.5)
            let now = app.buttons.allElementsBoundByIndex.map { "\($0.label)|\($0.identifier)" }
            print("TRIAL full-\(way): before \(before.sorted()), with 更多 open \(now)")
            try recorder.shoot("full-\(way)")
        }
        try recorder.finish()
    }
}
