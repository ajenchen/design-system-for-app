import SpecRecorderTesting
import XCTest

/// A page with something of its own at the bottom, in an app with tabs: TabBar.spec.md.
@MainActor
final class TabsAtBottomTests: XCTestCase {
    /// An open iPhone Duo that is held upright is as wide as an iPad, and has the tabs at the bottom all the same.
    func testFieldTakesThePlaceOfTheTabs() throws {
        continueAfterFailure = false
        let name = "layout-field-in-tabs"
        let isWanted = try ScreenRecorder.isWanted(name, in: "Layout", devices: ["duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("\(name)-upright", scene: "Layout/field-in-tabs")
        let app = recorder.app
        let photo = app.buttons["加入照片"].firstMatch
        let other = app.buttons["課程"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(other.exists && other.isHittable, "At the side the tabs stay")
        try recorder.turn(isWide: false)
        XCTAssertTrue(photo.waitForExistence(timeout: 10) && photo.isHittable, "The field is not there")
        XCTAssertFalse(other.exists && other.isHittable, "The tabs stand below the field")
        try recorder.shoot("field")
        // On the page before they are back.
        app.back.tap()
        XCTAssertTrue(other.waitForExistence(timeout: 10) && other.isHittable, "The tabs do not come back")
        try recorder.shoot("list")
        try recorder.finish()
    }
}
