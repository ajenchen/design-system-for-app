import SpecRecorderTesting
import XCTest

/// Walks through parcel-register.flow.json. The names of the screens are the names of the nodes there.
@MainActor
final class RegisterTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testRegister() throws {
        let recorder = try ScreenRecorder.flow("parcel-register")
        let app = recorder.app
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "form", on: app.buttons["登記到件"].firstMatch)
        try recorder.shootSettings(from: "list")
        try recorder.finish()
    }
}
