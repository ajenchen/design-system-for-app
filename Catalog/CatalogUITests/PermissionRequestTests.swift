import SpecRecorderTesting
import XCTest

@MainActor
final class PermissionRequestTests: XCTestCase {
    /// The page before the question of iOS stays when somebody pulls it down, and goes with its only button.
    func testExplanationStays() throws {
        let name = "permissionrequest-explain"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "PermissionRequest"), "This run does not record it")
        let recorder = try ScreenRecorder("\(name)-walk", scene: "PermissionRequest/explain")
        let app = recorder.app
        let next = app.buttons["繼續"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        for _ in 1...2 {
            app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).press(
                forDuration: 0.1, thenDragTo: app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
            )
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
        }
        XCTAssertTrue(next.isHittable, "The page is gone after it was pulled down")
        try recorder.shoot("pulled")
        next.tap()
        XCTAssertTrue(next.waitForNonExistence(timeout: 5), "The button does not close the page")
        try recorder.shoot("closed")
        try recorder.finish()
    }
}
