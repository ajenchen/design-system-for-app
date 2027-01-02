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
        // Each start of the app counts in the next of the three ways.
        for (round, wait) in [0, 0, 0, 0.3, 0.3, 0.3, 0.6, 0.6, 0.6, 1, 1, 1, 1.5, 1.5, 1.5].enumerated() {
            if round > 0 {
                app.putUpright()
                app.terminate()
                try recorder.restart()
            }
            pause(wait)
            layOnItsSide(app)
            pause(4.5)
            let windows = app.windows.allElementsBoundByIndex.map(\.identifier)
            let way = windows.first { $0.hasPrefix("way") }?.prefix(5) ?? "way ?"
            print("TRIAL turned \(way) after \(wait): height \(Int(send.frame.midY)) plus \(plus.frame) \(send.frame.maxY < 119.5 ? "right" : "WRONG")")
            print("TRIAL turned trace: \(windows)")
        }
        try recorder.shoot("turned")
        app.putUpright()
        try recorder.finish()
    }
}
