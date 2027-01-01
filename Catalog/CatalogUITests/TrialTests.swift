import SpecRecorderTesting
import XCTest

/// Only a trial: what each way says stands in its pictures, and who keeps the keyboard in lines that begin with TRIAL.
@MainActor
final class TrialTests: XCTestCase {
    func testNames() throws {
        continueAfterFailure = true
        try skipUnlessWanted("textfield-trial-a", in: "TextField")
        let recorder = try ScreenRecorder("textfield-trial-a-test", scene: "TextField/trial-a"), app = recorder.app
        for way in ["a", "b", "c"] {
            try recorder.restart(scene: "TextField/trial-\(way)")
            XCTAssertTrue(app.steppers.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
            for (number, name) in ["傳單", "名額", "系統"].enumerated() {
                let field = app.cells.element(boundBy: number).textFields.firstMatch
                for size in ["largest", "usual"] {
                    // Not on the name above it, and not on the buttons beside it.
                    let isReady = field.startWriting(at: CGVector(dx: 0.7, dy: 0.75))
                    app.buttons["換字級"].firstMatch.tap()
                    pause(1.5)
                    let keeps = field.value(forKey: "hasKeyboardFocus") as? Bool == true
                    print("TRIAL \(way) \(name), to \(size): ready \(isReady), keyboard after it \(keeps), \(field.frame)")
                }
            }
            for size in ["usual", "largest"] {
                let stepper = app.steppers.firstMatch
                let names = [stepper.label] + stepper.buttons.allElementsBoundByIndex.map(\.label)
                print("TRIAL \(way) \(size), stepper: \(names), fields: \(app.textFields.allElementsBoundByIndex.map(\.label))")
                try recorder.shoot("\(way)-\(size)")
                app.buttons["換字級"].firstMatch.tap()
                pause(1.5)
            }
        }
    }
}
