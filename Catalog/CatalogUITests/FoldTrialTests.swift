import SpecRecorderTesting
import XCTest

/// Temporary, see `FoldTrial`: how high every field is before and after the iPhone Duo is folded, three times.
@MainActor
final class FoldTrialTests: XCTestCase {
    func testFieldsAfterFolding() throws {
        let name = "textfield-trial-fold"
        continueAfterFailure = true
        try XCTSkipUnless(
            ScreenRecorder.isWanted(name, devices: ["duo"], iphone: false), "This run does not record it"
        )
        let recorder = try ScreenRecorder("\(name)-walk", scene: "TextField/trial-fold"), app = recorder.app
        addTeardownBlock { @MainActor in try? recorder.turnHinge(to: 180) }
        /// A slow machine needs more than the minute that the recorder waits.
        func fold(to degrees: Double) throws {
            for _ in 1...3 { if (try? recorder.turnHinge(to: degrees)) != nil { return } }
            try recorder.turnHinge(to: degrees)
        }
        func say(_ when: String) {
            for wait in [0.0, 3, 6] {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: wait))
                let fields = app.textFields.allElementsBoundByIndex.map { field in
                    "\(field.identifier.isEmpty ? field.label : field.identifier) \(Int(field.frame.width))x\(Int(field.frame.height))"
                }
                print("TRIAL fold \(when) +\(Int(wait)): \(fields.joined(separator: ", "))")
            }
        }
        try fold(to: 0)
        try recorder.restart()
        say("folded at first")
        try recorder.shoot("folded-0")
        for time in 1...3 {
            try fold(to: 180)
            say("open \(time)")
            try fold(to: 0)
            say("folded \(time)")
            try recorder.shoot("folded-\(time)")
        }
    }
}
