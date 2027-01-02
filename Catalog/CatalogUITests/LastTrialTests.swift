import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class LastTrialTests: XCTestCase {
    func testLinesOfAChangedComment() throws {
        try skipUnlessWanted("turned-trial", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("turned-trial", scene: "Comment/editing"), app = recorder.app
        let send = app.buttons["傳送編輯項目"].firstMatch, plus = app.buttons["加入照片"].firstMatch
        for (round, wait) in [0, 0.3, 0.6, 1, 1.5, 3, 0, 0.3, 0.6, 1, 1.5, 3].enumerated() {
            if round > 0 {
                app.putUpright()
                app.terminate()
                try recorder.restart()
            }
            pause(wait)
            layOnItsSide(app)
            let turned = Date.now
            // What a picture sees that is taken as soon as it stands still, and how long the empty line is there.
            if round % 2 == 1 { try recorder.settledPicture().write(to: recorder.folder.appending(path: "turned-\(round).png")) }
            var heights: [String] = []
            while Date.now.timeIntervalSince(turned) < 5 {
                heights.append(String(format: "%.1f:%.0f", Date.now.timeIntervalSince(turned), send.frame.midY))
                pause(0.1)
            }
            print("TRIAL turned after \(wait): height \(Int(send.frame.midY)) plus \(plus.frame) \(send.frame.maxY < 119.5 ? "right" : "WRONG") \(heights)")
        }
        try recorder.shoot("turned")
        app.putUpright()
        try recorder.finish()
    }

    func testLocationButtonAsItAppears() throws {
        try skipUnlessWanted("location-trial", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("location-trial", scene: "PermissionRequest/in-context")
        for round in 0..<8 {
            if round > 0 {
                if round % 2 == 0 { recorder.app.terminate() }
                try recorder.restart()
            }
            for moment in 0..<4 {
                try recorder.settledPicture().write(to: recorder.folder.appending(path: "location-\(round)-\(moment).png"))
                pause(1)
            }
        }
        try recorder.shoot("location")
        try recorder.finish()
    }
}
