import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class RedoTrialTests: XCTestCase {
    func testKeyboardWithoutAField() throws {
        try skipUnlessWanted("redo-trial", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("redo-trial", scene: "Undo/redo"), app = recorder.app
        let undo = app.buttons["還原移除"].firstMatch, again = app.buttons["重做移除"].firstMatch
        func say(_ round: Int, _ moment: String) throws {
            try recorder.settledPicture().write(to: recorder.folder.appending(path: "redo-\(round)-\(moment).png"))
            let way = app.windows.allElementsBoundByIndex.map(\.identifier).first { $0.hasPrefix("way") } ?? "way ?"
            let keyboard = app.keyboards.firstMatch
            print("TRIAL redo \(round) \(way) \(moment): keyboard \(keyboard.exists ? "\(keyboard.frame)" : "none")")
        }
        // Each start of the app takes the next of the three ways.
        for round in 0..<9 {
            if round > 0 {
                app.terminate()
                try recorder.restart()
            }
            XCTAssertTrue(undo.waitForExistence(timeout: 20))
            if round >= 3 { pause(2) }
            if round < 6 {
                // As the recording does it.
                undo.tap()
                XCTAssertTrue(again.waitForExistence(timeout: 5))
                again.tap()
                try say(round, "menu")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
                pause(1)
                try say(round, "closed")
            } else {
                // While there is still something to take back.
                undo.press(forDuration: 1)
                try say(round, "long")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
                pause(1)
            }
            app.staticTexts["三腳架"].firstMatch.press(forDuration: 1)
            try say(round, "row")
        }
        try recorder.finish()
    }
}
