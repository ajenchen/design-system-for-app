import SpecRecorderTesting
import XCTest

/// Walks through workshop-registration.flow.json. The names of the screens are the names of the nodes there.
@MainActor
final class WorkshopRegistrationTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testRegistration() throws {
        let recorder = try ScreenRecorder.flow("workshop-registration")
        let app = recorder.app
        try recorder.shoot("list")
        // A row in a list is one button whose label holds all its text.
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "修理腳踏車")).firstMatch
        try recorder.step(from: "list", to: "detail", on: row)
        try recorder.step(from: "detail", to: "registered", on: app.buttons["報名"].firstMatch)

        try recorder.shootSettings(from: "list")
        try recorder.finish()
    }
}
