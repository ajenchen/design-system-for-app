import SpecRecorderTesting
import XCTest

///     Record now: permissionrequest-explain on iphone ipad duo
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
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).press(
                forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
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

    /// As soon as it opens somebody sees its only button, or that the page goes on: something is cut off at the end.
    func testLargestTextLeadsToTheButton() throws {
        let name = "permissionrequest-explain"
        let isWanted = try ScreenRecorder.isWanted(name, in: "PermissionRequest", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("\(name)-largest", scene: "PermissionRequest/explain")
        try recorder.restart(.largest)
        let (app, next) = (recorder.app, recorder.app.buttons["繼續"].firstMatch)
        XCTAssertTrue(next.waitForExistence(timeout: 20), app.debugDescription)
        let page = app.scrollViews.containing(.button, identifier: "繼續").firstMatch.frame.intersection(app.frame)
        let words = app.staticTexts.allElementsBoundByIndex + [next]
        let isCutOff = words.contains { $0.frame.minY < page.maxY - 10 && $0.frame.maxY > page.maxY + 10 }
        XCTAssertTrue(next.frame.maxY <= page.maxY || isCutOff, "\(next.frame) in \(page)")
    }
}
