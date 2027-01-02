import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class ClearTrialTests: XCTestCase {
    func testClearButtonAsRecorded() throws {
        continueAfterFailure = true
        let recorder = try ScreenRecorder.flow("equipment-loan-borrow", product: "equipment-loan"), app = recorder.app
        let purpose = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "選填")).firstMatch
        func more(_ round: String) throws {
            print("TRIAL clear \(round) trace: \(app.windows.allElementsBoundByIndex.map(\.identifier))")
            pause(3)
            try recorder.shoot("\(round)-later")
            purpose.write("燈")
            try recorder.shoot("\(round)-more")
            print("TRIAL clear \(round) more trace: \(app.windows.allElementsBoundByIndex.map(\.identifier))")
        }
        // As testBorrow does it.
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "sort", on: app.buttons["更多"].firstMatch)
        try recorder.restart()
        try recorder.step(from: "list", to: "detail", on: app.row("天文望遠鏡"))
        try recorder.step(from: "detail", to: "form", on: app.buttons["借用"].firstMatch)
        try recorder.step(from: "form", to: "purpose", on: purpose) { $0.write("看月全食") }
        try more("a")
        // Without the other looks before it.
        try recorder.restart()
        try recorder.step(from: "list", to: "b-detail", on: app.row("天文望遠鏡"))
        try recorder.step(from: "detail", to: "b-form", on: app.buttons["借用"].firstMatch)
        try recorder.step(from: "form", to: "b-purpose", on: purpose) { $0.write("看月全食") }
        try more("b")
        // Without a picture of the form.
        try recorder.restart()
        app.row("天文望遠鏡").tap()
        app.buttons["借用"].firstMatch.tap()
        XCTAssertTrue(purpose.waitForExistence(timeout: 10), app.debugDescription)
        purpose.write("看月全食")
        try recorder.shoot("c-purpose")
        try more("c")
        // With it.
        try recorder.restart()
        app.row("天文望遠鏡").tap()
        app.buttons["借用"].firstMatch.tap()
        XCTAssertTrue(purpose.waitForExistence(timeout: 10), app.debugDescription)
        try recorder.shoot("d-form")
        purpose.write("看月全食")
        try recorder.shoot("d-purpose")
        try more("d")
        try recorder.finish()
    }
}
