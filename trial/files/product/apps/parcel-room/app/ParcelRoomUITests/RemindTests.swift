import SpecRecorderTesting
import XCTest

/// Walks through parcel-remind.flow.json. The names of the screens are the names of the nodes there.
@MainActor
final class RemindTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testRemind() throws {
        let recorder = try ScreenRecorder.flow("parcel-remind")
        let app = recorder.app
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "choosing", on: app.buttons["更多"].firstMatch) {
            $0.tap()
            app.buttons["選取"].firstMatch.tap()
        }
        app.row("山風快遞").tap()
        try recorder.step(from: "choosing", to: "reminded", on: app.buttons["提醒住戶"].firstMatch)
        try recorder.shootSettings(from: "list")
        try recorder.finish()
    }
}
