import SpecRecorderTesting
import XCTest

/// Walks through parcel-fold.flow.json on an iPhone Duo, and puts it back as it was.
@MainActor
final class FoldTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testFold() throws {
        let recorder = try ScreenRecorder.flow("parcel-fold")
        try recorder.shoot("list")
        try recorder.change(from: "list", to: "half") { try recorder.turnHinge(to: 110) }
        try recorder.change(from: "half", to: "upright") {
            try recorder.turnHinge(to: 180)
            try recorder.turn(isWide: false)
        }
        try recorder.change(from: "upright", to: "sideways") {
            try recorder.turnHinge(to: 0)
            try recorder.turn(isWide: true)
        }
        try recorder.turnHinge(to: 180)
        try recorder.finish()
    }
}
