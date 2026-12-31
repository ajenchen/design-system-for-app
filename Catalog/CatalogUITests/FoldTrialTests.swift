import SpecRecorderTesting
import XCTest

/// Temporary, see `FoldTrial`: how high every field is before and after the iPhone Duo is folded, three times.
@MainActor
final class FoldTrialTests: XCTestCase {
    func testFieldsAfterFolding() throws {
        let name = "textfield-trial-fold"
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted(name) && ProcessInfo.processInfo.environment["RECORDING_DEVICE"] == "duo", "This run does not record it")
        let recorder = try ScreenRecorder("\(name)-walk", scene: "TextField/trial-fold"), app = recorder.app
        addTeardownBlock { @MainActor in try? recorder.turnHinge(to: 180) }
        func say(_ when: String) {
            for wait in [0, 3] {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: Double(wait)))
                let fields = app.textFields.allElementsBoundByIndex.map { field in
                    "\(field.identifier.isEmpty ? field.label : field.identifier) \(Int(field.frame.width))x\(Int(field.frame.height))"
                }
                print("TRIAL fold \(when) +\(wait): \(fields.joined(separator: ", "))")
            }
        }
        try recorder.turnHinge(to: 0)
        try recorder.restart()
        say("folded at first")
        for time in 1...3 {
            try recorder.turnHinge(to: 180)
            say("open \(time)")
            try recorder.turnHinge(to: 0)
            say("folded \(time)")
            try recorder.shoot("folded-\(time)")
        }
    }
}
