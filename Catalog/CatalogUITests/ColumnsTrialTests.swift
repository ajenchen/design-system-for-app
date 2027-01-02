import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class ColumnsTrialTests: XCTestCase {
    func testListAfterThePhoneWasUpright() throws {
        try skipUnlessWanted("columns-trial", in: "none", devices: ["duo"])
        continueAfterFailure = true
        let recorder = try ScreenRecorder("columns-trial", scene: "List/middle"), app = recorder.app
        func say(_ round: Int, _ moment: String) throws {
            pause(2)
            let way = app.windows.allElementsBoundByIndex.map(\.identifier).first { $0.hasPrefix("way") } ?? "way ?"
            let row = app.cells.containing(.staticText, identifier: "投影機").firstMatch
            try recorder.settledPicture().write(to: recorder.folder.appending(path: "columns-\(round)-\(moment).png"))
            print("TRIAL columns \(round) \(way) \(moment): row \(row.exists ? "\(row.frame)" : "none"), window \(app.windows.firstMatch.frame.size)")
        }
        // Each start of the app takes the next of the three ways.
        for round in 0..<6 {
            try recorder.turnHinge(to: 180)
            try recorder.turn(isWide: true)
            if round > 0 {
                app.terminate()
                try recorder.restart()
            }
            try say(round, "a-open")
            try recorder.turn(isWide: false)
            try say(round, "b-upright")
            if round < 3 {
                try recorder.turn(isWide: true)
                try say(round, "c-wide-again")
                try recorder.turn(isWide: false)
                pause(2)
            }
            try recorder.turnHinge(to: 0)
            try say(round, "d-folded")
            if round >= 3 {
                // As the walk of the product does it.
                try recorder.turn(isWide: true)
                try recorder.turn(isWide: false)
            }
            try recorder.turnHinge(to: 180)
            try say(round, "e-open-again")
            try recorder.turn(isWide: true)
            try say(round, "f-wide")
        }
        try recorder.finish()
    }
}
