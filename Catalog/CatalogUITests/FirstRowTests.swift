import SpecRecorderTesting
import XCTest

/// A list beside what it opens: NavigationBar.spec.md 「寬螢幕」.
@MainActor
final class FirstRowTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Where both columns are there, the first row is open from the start, also on an iPhone Duo that somebody opens
    /// while it shows the list. Where one page comes after the other, people start with the list.
    func testFirstRowIsOpenBesideTheList() throws {
        let isWanted = try ScreenRecorder.isWanted("navigationbar-split", in: "NavigationBar", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("navigationbar-split-first", scene: "NavigationBar/split")
        let device = ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone"
        if device == "iphone" { return expectList(in: recorder.app) }
        expectFirstRow(in: recorder.app)
        guard device == "duo" else { return }
        try recorder.turnHinge(to: 0)
        try recorder.restart()
        expectList(in: recorder.app)
        try recorder.turnHinge(to: 180)
        expectFirstRow(in: recorder.app)
    }

    /// As in Contacts, where another list has been chosen: `wide-contacts-list-chosen`.
    func testAnotherGroupOpensNothing() throws {
        let isWanted = try ScreenRecorder.isWanted("list-middle", in: "List", devices: ["ipad", "duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("list-middle-group", scene: "List/middle").app
        expectFirstRow(in: app)
        let groups = app.staticTexts["器材借用"].firstMatch
        let named = app.staticTexts.matching(NSPredicate(format: "label == %@", "借出中"))
        if !groups.exists || !groups.isHittable {
            // The tag of a row says the same. The column that slides over the list is there before its own rows are.
            let tags = named.count
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "側邊欄")).firstMatch.tap()
            for _ in 0..<50 where named.count <= tags { RunLoop.current.run(until: .now + 0.2) }
        }
        XCTAssertTrue(groups.waitForExistence(timeout: 10), app.debugDescription)
        RunLoop.current.run(until: .now + 1)
        // The tag stands further right.
        let group = named.allElementsBoundByIndex.min { $0.frame.minX < $1.frame.minX }
        try XCTUnwrap(group).tap()
        XCTAssertTrue(app.staticTexts["未選取器材"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(hoursOfFirst(in: app).exists, "What was open is still there")
    }

    /// When people can fetch the first one. Only its own page says so.
    private func hoursOfFirst(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "13:00–21:00")).firstMatch
    }

    private func expectFirstRow(in app: XCUIApplication) {
        XCTAssertTrue(hoursOfFirst(in: app).waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertFalse(app.staticTexts["未選取器材"].exists, "Nothing is open")
    }

    private func expectList(in app: XCUIApplication) {
        let row = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "三腳架")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20) && row.isHittable, app.debugDescription)
        XCTAssertFalse(hoursOfFirst(in: app).exists, "The page of the first row lies on the list")
    }
}
