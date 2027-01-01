import SpecRecorderTesting
import XCTest

/// Only a trial, and goes away with its answer.
@MainActor
final class TwoFingersTests: XCTestCase {
    /// Who hears two fingers over something that scrolls, in every way of listening, and on what they have to be put. It proves
    /// nothing by itself: what was heard is in the log, in lines that begin with `two fingers:`.
    func testTwoFingers() throws {
        let name = "iosfaults-two-fingers"
        try skipUnlessWanted(name, in: "IOSFaults")
        continueAfterFailure = true
        let recorder = try ScreenRecorder(name, scene: "IOSFaults/two-fingers"), app = recorder.app
        let heard = app.staticTexts["heard"].firstMatch
        XCTAssertTrue(heard.waitForExistence(timeout: 10), app.debugDescription)
        var seen: Set<String> = []
        // Twenty-one pages, and never more when one does not go on.
        for _ in 0..<30 {
            pause(0.5)
            let page = heard.label.components(separatedBy: " | ")[0]
            guard seen.insert(page).inserted else { break }
            // The first row below the bar: 4 is in the middle, and 7 at the edge, where XCTest leaves out the last 50 points.
            let box = app.buttons["4"].firstMatch, edge = app.buttons["7"].firstMatch
            var places = [("box", box), ("window", app.windows.firstMatch)]
            if page.hasSuffix("simultaneous") || page.hasSuffix("recognizer") {
                places += [("scroll view", app.scrollViews.firstMatch), ("edge", edge), ("app", app)]
            }
            for (place, element) in places {
                for (scale, velocity) in [(1.5, 1.0), (0.5, -1.0)] {
                    let before = touches(heard)
                    element.pinch(withScale: scale, velocity: velocity)
                    pause(0.4)
                    let after = heard.label
                    let isNew = touches(heard) != before
                    print("two fingers: \(scale) on \(place) | \(isNew ? "" : "NOTHING CAME DOWN | ")\(after)")
                }
            }
            app.buttons["Next"].firstMatch.tap()
        }
        XCTAssertEqual(seen.count, 21, "Some pages did not come: \(seen.sorted())")
        try recorder.finish()
    }

    /// The number of the touch in „list first gesture | touch 3: fingers 2 …".
    private func touches(_ heard: XCUIElement) -> String {
        let parts = heard.label.components(separatedBy: " | ")
        return parts.count > 1 ? parts[1].components(separatedBy: ":")[0] : heard.label
    }
}
