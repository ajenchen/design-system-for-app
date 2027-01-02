import SpecRecorderTesting
import XCTest

/// Temporary: in which ways iOS shows the tip of a button with only a symbol in the title bar.
@MainActor
final class TipTrialTests: XCTestCase {
    func testTipTrial() throws {
        let name = "tip-trial"
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted(name, devices: ["ipad", "duo"]), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "Tip/trial-bar"), app = recorder.app
        let bar = [
            "Tip/trial-bar", "Tip/trial-bar-words", "Tip/trial-bar-arrow", "Tip/trial-bar-arrow-below",
            "Tip/trial-bar-image", "Tip/trial-bar-image-arrow", "Tip/trial-bar-inside", "Tip/trial-bar-both",
        ]
        let above = ["Tip/trial-above-inset", "Tip/trial-above-bar", "Tip/trial-above-row", "Tip/trial-hint-row"]
        for page in bar + above {
            let looks: [ScreenRecorder.Look] = above.contains(page) ? [.standard, .largest] : [.standard]
            for look in looks {
                try recorder.restart(look, scene: page)
                let button = app.buttons["選取件地點"].firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
                let tip = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "label CONTAINS '只看附近的器材'")).firstMatch
                // Long enough for a tip that comes late.
                let isThere = tip.waitForExistence(timeout: 10)
                let picture = page.dropFirst("Tip/trial-".count) + (look == .standard ? "" : "-\(look.rawValue)")
                print("TRIAL \(picture): there \(isThere), tip \(isThere ? tip.frame : .zero), button \(button.frame)")
                try recorder.shoot(String(picture))
            }
        }
        try recorder.finish()
    }
}
