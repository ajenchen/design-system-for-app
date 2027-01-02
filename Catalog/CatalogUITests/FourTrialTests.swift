import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class FourTrialTests: XCTestCase {
    func testLineOfAChangedComment() throws {
        try skipUnlessWanted("four-trial-comment", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("four-trial-comment", scene: "Comment/editing"), app = recorder.app
        let send = app.buttons["傳送編輯項目"].firstMatch, plus = app.buttons["加入照片"].firstMatch
        for (round, wait) in [0.0, 1, 4].enumerated() {
            if round > 0 {
                app.putUpright()
                app.terminate()
                try recorder.restart()
            }
            pause(wait)
            layOnItsSide(app)
            for _ in 0..<12 {
                pause(0.5)
                print("TRIAL comment \(wait): ✓ \(send.frame) plus \(plus.frame) title \(app.navigationBars.firstMatch.frame)")
            }
            print("TRIAL comment \(wait) trace: \(app.windows.allElementsBoundByIndex.map(\.identifier))")
            try recorder.shoot("turned-\(round)")
        }
        app.putUpright()
        try recorder.finish()
    }

    func testRowThatSomebodyComesBackTo() throws {
        try skipUnlessWanted("four-trial-undo", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("four-trial-undo", scene: "Undo/list"), app = recorder.app
        let undo = app.buttons["還原移除"].firstMatch, again = app.buttons["重做移除"].firstMatch
        let row = app.staticTexts["投影機"].firstMatch
        for round in 0..<14 {
            if round > 0 {
                app.terminate()
                try recorder.restart()
            }
            print("TRIAL undo \(round): \(undo.waitForExistence(timeout: 10)), 投影機 at first \(row.exists)")
            if round % 2 == 1 { pause(2) }
            app.buttons["借用中"].firstMatch.tap()
            _ = undo.waitForNonExistence(timeout: 5)
            if round % 3 > 0 { app.typeKey("z", modifierFlags: .command) }
            app.buttons["喜好項目"].firstMatch.tap()
            let start = Date.now
            for sample in 0..<8 {
                let isThere = row.exists
                print("TRIAL undo \(round) ⌘Z \(round % 3 > 0) after \(String(format: "%.1f", Date.now.timeIntervalSince(start))): "
                    + "投影機 \(isThere) \(isThere ? "\(row.frame) \(row.isHittable)" : ""), 還原 \(undo.exists), 重做 \(again.exists), rows \(app.cells.count)")
                if isThere, sample < 2 { try recorder.shoot("there-\(round)-\(sample)") }
                pause(0.3)
            }
        }
        try recorder.finish()
    }
}
