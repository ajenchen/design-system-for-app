import SpecRecorderTesting
import XCTest

/// Walks through parcel-role.flow.json. The names of the screens are the names of the nodes there.
@MainActor
final class RoleTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testRole() throws {
        let recorder = try ScreenRecorder.flow("parcel-role")
        let app = recorder.app
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "roles", on: app.buttons["使用身分"].firstMatch)
        try recorder.step(from: "roles", to: "resident", on: app.buttons["住戶"].firstMatch)
        try recorder.shootSettings(from: "list")
        try recorder.finish()
    }
}
