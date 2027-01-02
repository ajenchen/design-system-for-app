import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class ClearTrialTests: XCTestCase {
    func testClearButtonInASheet() throws {
        try skipUnlessWanted("clear-trial", in: "none", devices: ["ipad"])
        continueAfterFailure = true
        let recorder = try ScreenRecorder("clear-trial", scene: "equipment-loan"), app = recorder.app
        let purpose = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "選填")).firstMatch
        for round in 0..<5 {
            if round > 0 { try recorder.restart() }
            app.row("天文望遠鏡").tap()
            app.buttons["借用"].firstMatch.tap()
            XCTAssertTrue(purpose.waitForExistence(timeout: 10), app.debugDescription)
            switch round {
            case 0, 3: try recorder.shoot("form-\(round)")
            case 1: pause(0.2)
            default: pause(3)
            }
            if round == 4 {
                purpose.startWriting()
                pause(2)
                purpose.typeText("看月全食")
            } else {
                purpose.write("看月全食")
            }
            pause(2)
            try recorder.shoot("round-\(round)")
            print("TRIAL clear \(round) trace: \(app.windows.allElementsBoundByIndex.map(\.identifier))")
            purpose.write("燈")
            pause(2)
            try recorder.shoot("round-\(round)-more")
            print("TRIAL clear \(round) more trace: \(app.windows.allElementsBoundByIndex.map(\.identifier))")
        }
        try recorder.finish()
    }
}
