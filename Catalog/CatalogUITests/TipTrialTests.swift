import SpecRecorderTesting
import XCTest

/// Temporary: TipTrial.
@MainActor
final class TipTrialTests: XCTestCase {
    private let ways = ["image", "icon", "label", "outside", "hosted", "plain"]

    func testTipTrial() throws {
        let name = "tip-trial"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, devices: ["ipad", "duo"]), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "Tip/trial-bar-plain"), app = recorder.app
        let button = app.buttons["選取件地點"].firstMatch
        let tip = app.staticTexts["只看附近的器材"].firstMatch
        for way in ways {
            try recorder.restart(scene: "Tip/trial-bar-\(way)")
            XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
            let isThere = tip.waitForExistence(timeout: 10)
            print("TRIAL bar-\(way): tip \(isThere ? "\(tip.frame)" : "none"), button \(button.frame)")
            try recorder.shoot("bar-\(way)")
        }
        for way in ways {
            try recorder.restart(scene: "Tip/trial-full-\(way)")
            let more = app.buttons["更多"].firstMatch
            let isFull = more.waitForExistence(timeout: 20)
            guard isFull else {
                print("TRIAL full-\(way): no 更多, \(app.navigationBars.buttons.allElementsBoundByIndex.map(\.label))")
                continue
            }
            // A tip that is open takes the first tap.
            if tip.waitForExistence(timeout: 3) {
                print("TRIAL full-\(way): the tip is at \(tip.frame)")
                tip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 12)).tap()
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

    /// What is left where the tip was. `plain` never had one.
    func testClosedTipTrial() throws {
        let name = "tip-trial"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, devices: ["ipad", "duo"]), "This run does not record it")
        let recorder = try ScreenRecorder("tip-trial-closed", scene: "Tip/trial-closed-plain"), app = recorder.app
        let title = app.staticTexts["借用中"].firstMatch, tip = app.staticTexts["只看附近的器材"].firstMatch
        for way in ["closed-plain", "closed-section", "closed-group", "closed-updates", "arrow"] {
            try recorder.restart(scene: "Tip/trial-\(way)")
            XCTAssertTrue(title.waitForExistence(timeout: 20), app.debugDescription)
            let isThere = way != "closed-plain" && tip.waitForExistence(timeout: 10)
            pause(1)
            let open = title.frame.minY
            try recorder.shoot(way)
            if isThere {
                app.buttons["關閉"].firstMatch.tap()
                _ = tip.waitForNonExistence(timeout: 10)
                pause(1.5)
                try recorder.shoot("\(way)-closed")
            }
            print("TRIAL \(way): tip \(isThere), title below at \(open), after it was closed at \(title.frame.minY)")
        }
        try recorder.finish()
    }
}
