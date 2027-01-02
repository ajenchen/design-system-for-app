import SpecRecorderTesting
import XCTest

/// TRIAL: a finger that goes over the circles of several rows chooses them, and once more takes them back.
@MainActor
final class SweepTests: XCTestCase {
    func testSweep() throws {
        try skipUnlessWanted("sweep", in: "none", devices: ["ipad"])
        continueAfterFailure = true
        let recorder = try ScreenRecorder("sweep", scene: "List/reports"), app = recorder.app
        for (name, velocity) in [("slow", XCUIGestureVelocity.slow), ("default", .default), ("fast", .fast)] {
            try recorder.restart()
            let edit = app.buttons["編輯"].firstMatch
            XCTAssertTrue(edit.waitForExistence(timeout: 20), app.debugDescription)
            edit.tap()
            pause(1.5)
            let names = ["冷氣在滴水", "水管漏水", "大門關不緊", "投影機開不了", "樓梯的燈一直閃", "還書箱卡住了"]
            let frames = names.compactMap { app.row($0).exists ? app.row($0).frame : nil }.sorted { $0.minY < $1.minY }.prefix(4)
            func say(_ moment: String) {
                pause(1.5)
                let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
                let log = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'log '")).firstMatch
                print("TRIAL sweep \(name) \(moment): \(bars), \(log.exists ? log.label : "no log")")
                try? recorder.shoot("\(name)-\(moment)")
            }
            func sweep(from first: Int, to last: Int, x: CGFloat) {
                let origin = app.coordinate(withNormalizedOffset: .zero)
                let start = origin.withOffset(CGVector(dx: frames[0].minX + x, dy: frames[first].midY))
                let end = origin.withOffset(CGVector(dx: frames[0].minX + x, dy: frames[last].midY))
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: 0.3)
            }
            print("TRIAL sweep \(name) rows: \(frames)")
            say("0-nothing")
            sweep(from: 0, to: 3, x: 26)
            say("1-down")
            sweep(from: 0, to: 3, x: 26)
            say("2-again")
            // And where several were chosen one after the other.
            for frame in frames.prefix(3) {
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            }
            say("3-taps")
            sweep(from: 2, to: 0, x: 26)
            say("4-up")
        }
    }
}
