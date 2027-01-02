import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class TurnedTrialTests: XCTestCase {
    func testLinesOfAChangedComment() throws {
        try skipUnlessWanted("turned-trial", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("turned-trial", scene: "Comment/editing"), app = recorder.app
        let send = app.buttons["傳送編輯項目"].firstMatch, plus = app.buttons["加入照片"].firstMatch
        for (round, wait) in [0, 0.3, 0.6, 1, 1.5, 4, 0, 1.5].enumerated() {
            if round > 0 {
                app.putUpright()
                app.terminate()
                try recorder.restart()
            }
            pause(wait)
            layOnItsSide(app)
            pause(7)
            print("TRIAL turned \(wait): ✓ \(send.frame) plus \(plus.frame)")
            print("TRIAL turned \(wait) trace: \(app.windows.allElementsBoundByIndex.map(\.identifier))")
        }
        try recorder.shoot("turned")
        app.putUpright()
        try recorder.finish()
    }
}
