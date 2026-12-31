import SpecRecorderTesting
import XCTest

/// Walks through parcel-collect.flow.json. The names of the screens are the names of the nodes there.
@MainActor
final class CollectTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testCollect() throws {
        let recorder = try ScreenRecorder.flow("parcel-collect")
        let app = recorder.app
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "detail", on: app.row("青鳥物流"))
        try recorder.step(from: "detail", to: "pickup", on: app.buttons["簽收"].firstMatch)
        app.textFields.firstMatch.write("172")
        try recorder.step(from: "pickup", to: "collected", on: app.buttons["確認簽收"].firstMatch)
        try recorder.shootSettings(from: "list")
        try recorder.finish()
    }
}
