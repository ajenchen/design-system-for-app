import SpecRecorderTesting
import XCTest

@MainActor
final class PermissionRequestTests: XCTestCase {
    /// The page before the question of iOS stays when somebody pulls it down, and goes with its only button.
    func testExplanationStays() throws {
        let name = "permissionrequest-explain"
        try skipUnlessWanted(name, in: "PermissionRequest")
        let recorder = try ScreenRecorder("\(name)-walk", scene: "PermissionRequest/explain")
        let app = recorder.app
        let next = app.buttons["繼續"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        for _ in 1...2 {
            app.pullDownSheet()
            pause(2)
        }
        XCTAssertTrue(next.isHittable, "The page is gone after it was pulled down")
        try recorder.shoot("pulled")
        next.tap()
        XCTAssertTrue(next.waitForNonExistence(timeout: 5), "The button does not close the page")
        try recorder.shoot("closed")
        try recorder.finish()
    }

    /// `LocationButton` keeps one size until it is given a font. iOS draws it, and it is in no list of what is on the page:
    /// the picture is measured.
    func testLocationButtonGrowsWithTheText() throws {
        try skipUnlessWanted("permissionrequest-in-context", in: "PermissionRequest")
        let recorder = try ScreenRecorder("permissionrequest-in-context-test", scene: "PermissionRequest/in-context")
        let standard = try heightOfLocationButton(recorder)
        XCTAssertGreaterThan(standard, 20, "There is no button")
        try recorder.restart(.largest)
        XCTAssertGreaterThan(try heightOfLocationButton(recorder), standard * 1.5, "Its words keep their size")
    }

    /// The first thing with a colour on the page.
    private func heightOfLocationButton(_ recorder: ScreenRecorder) throws -> CGFloat {
        XCTAssertTrue(recorder.app.staticTexts["取件地點"].firstMatch.waitForExistence(timeout: 20))
        pause(1)
        let picture = try Picture(recorder)
        return stride(from: CGFloat(40), to: 90, by: 2).map { x in
            let button = picture.runs(at: x, from: 120, to: 300).filter(\.isColored)
            return (button.last?.bottom ?? 0) - (button.first?.top ?? 0)
        }.max() ?? 0
    }
}
