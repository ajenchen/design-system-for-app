import SpecRecorderTesting
import XCTest

/// TRIAL: an app that opens in a narrow window of an iPad begins with the list, and not with its first item.
@MainActor
final class NarrowTests: XCTestCase {
    func testNarrow() throws {
        try skipUnlessWanted("narrow", in: "none", devices: ["ipad"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("narrow", scene: "List/reports"), app = recorder.app
        let arguments = app.launchArguments
        for scene in ["List/reports", "equipment-loan", "Layout/columns", "List/middle"] {
            for settles in [0, 1, 200, 1500] {
                app.terminate()
                app.launchArguments = arguments + ["-narrowed", "YES", "-settles", "\(settles)"]
                try recorder.restart(scene: scene)
                pause(2)
                let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
                let back = app.buttons["BackButton"].firstMatch.exists, rows = app.cells.count
                print("TRIAL narrow \(scene) settles \(settles): back \(back), \(rows) rows, \(bars), width \(app.windows.firstMatch.frame.width)")
                try recorder.shoot("\(scene.replacing("/", with: "-"))-\(settles)")
            }
        }
    }
}
