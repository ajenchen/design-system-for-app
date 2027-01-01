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
        // The tag of a row in the list says the same. A row with nothing but its name is a button without a text in it.
        let group = app.collectionViews["側邊欄"].cells.containing(NSPredicate(format: "label == %@", "借出中")).firstMatch
        if !group.exists || !group.isHittable {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "側邊欄")).firstMatch.tap()
        }
        XCTAssertTrue(group.waitForExistence(timeout: 10), app.debugDescription)
        // The column slides over the list.
        RunLoop.current.run(until: .now + 1)
        group.tap()
        XCTAssertTrue(app.staticTexts["未選取器材"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(hoursOfFirst(in: app).exists, "What was open is still there")
    }

    /// When choosing is over iOS empties the selection. Nobody has closed the page beside the list: it stays, and its row
    /// is marked again.
    func testOpenRowStaysWhenChoosingIsOver() throws {
        let isWanted = try ScreenRecorder.isWanted("list-reports", in: "List", devices: ["ipad", "duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("list-reports-chosen", scene: "List/reports").app
        func row(_ name: String) -> XCUIElement {
            app.cells.containing(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        }
        let page = app.staticTexts["水滴在小說那一排的書架上，先用水桶接著。"].firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 20), app.debugDescription)
        app.buttons["編輯"].firstMatch.tap()
        row("大門關不緊").tap()
        XCTAssertTrue(app.navigationBars["已選取1件"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["標示為已處理"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["全部通報"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(page.exists, "The page of the open row closes when choosing is over")
        let isMarked = NSPredicate(format: "isSelected == true")
        let marked = XCTNSPredicateExpectation(predicate: isMarked, object: row("冷氣在滴水"))
        XCTAssertEqual(XCTWaiter().wait(for: [marked], timeout: 10), .completed, "The row of the open page is not marked")
    }

    /// When people can fetch the first one. Only its own page says so.
    private func hoursOfFirst(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "下午1:00")).firstMatch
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
