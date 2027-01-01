import SpecRecorderTesting
import XCTest

/// Walks through the flows in Products/EquipmentLoan/*.flow.json. The names of the screens are the names of the nodes
/// there.
@MainActor
final class EquipmentLoanTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testBorrow() throws {
        let recorder = try ScreenRecorder.flow("equipment-loan-borrow", product: "equipment-loan")
        let app = recorder.app
        try recorder.shoot("list")
        let isBesideItem = app.collectionViews.firstMatch.frame.width < app.windows.firstMatch.frame.width * 0.8
        // On an open iPhone Duo its name is only on the page, not in the title bar.
        XCTAssertEqual(app.buttons["借用"].exists, isBesideItem, "Only beside the list the first one is open")
        try recorder.step(from: "list", to: "sort", on: app.buttons["更多"].firstMatch)

        try recorder.restart()
        try recorder.step(from: "list", to: "available", on: available(in: app))
        try recorder.step(from: "available", to: "places", on: app.buttons["取件地點"].firstMatch)
        try recorder.step(from: "places", to: "filtered", on: app.buttons["圖書室"].firstMatch)

        try recorder.restart()
        let telescope = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "天文望遠鏡")).firstMatch
        try recorder.step(from: "list", to: "detail", on: telescope)
        try recorder.step(from: "detail", to: "form", on: app.buttons["借用"].firstMatch)
        let purpose = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "選填")).firstMatch
        try recorder.step(from: "form", to: "purpose", on: purpose) {
            $0.write("看月全食")
        }
        let bar = app.navigationBars["借用天文望遠鏡"].firstMatch
        let discard = app.buttons["捨棄所作更動"].firstMatch
        try recorder.step(from: "purpose", to: "leaving", on: bar) { app.pullDown($0) }
        XCTAssertTrue(discard.exists, "Nothing asks when the sheet is pulled down")
        app.closeQuestion()
        XCTAssertTrue(bar.isHittable, "What was filled in is gone after the sheet was pulled down")
        // A folded iPhone Duo has it in the column of buttons at the side.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["取消", "關閉"])).onTop.tap()
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "The cancel button does not ask")
        app.closeQuestion()
        try recorder.step(from: "purpose", to: "borrowed", on: app.buttons["確認借用"].firstMatch)

        try recorder.restart()
        let field = app.searchFields.firstMatch
        try recorder.step(from: "list", to: "search", on: app.search) {
            $0.startWriting()
            field.typeText("燈")
        }
        XCTAssertEqual(app.buttons["借用"].exists, isBesideItem, "As in Contacts, a search changes nothing beside the list")
        try recorder.step(from: "search", to: "no-results", on: field) {
            $0.write(XCUIKeyboardKey.delete.rawValue + "帳篷")
        }

        try recorder.change(from: "detail", to: "dark") {
            try recorder.restart(.dark)
            telescope.tap()
        }
        try recorder.change(from: "dark", to: "largest") {
            try recorder.restart(.largest)
            telescope.tap()
        }
        try recorder.finish()
    }

    /// Folded, opened, half folded and turned. Whatever somebody has filled in stays, and so does the page.
    func testFold() throws {
        let recorder = try ScreenRecorder.flow("equipment-loan-fold", product: "equipment-loan")
        let app = recorder.app
        func row(_ name: String) -> XCUIElement {
            app.cells.containing(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        }
        let purpose = app.textFields.matching(NSPredicate(format: "label == %@ OR placeholderValue == %@", "用途", "選填")).firstMatch
        let end = CGVector(dx: 0.97, dy: 0.5)
        try recorder.turnHinge(to: 0)
        try recorder.restart()
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "detail", on: row("天文望遠鏡"))
        try recorder.step(from: "detail", to: "form", on: app.buttons["借用"].firstMatch)
        try recorder.step(from: "form", to: "writing", on: purpose) { $0.write("看月") }
        purpose.startWriting(at: end)
        try recorder.change(from: "writing", to: "opened") {
            try recorder.turnHinge(to: 180)
            XCTAssertTrue(purpose.waitForExistence(timeout: 10) && purpose.isHittable, "The form is gone: \(app.debugDescription)")
            XCTAssertEqual(purpose.value as? String, "看月", "What was written is gone")
        }
        try recorder.step(from: "opened", to: "written", on: purpose) { $0.write("全食", at: end) }
        try recorder.step(from: "written", to: "borrowed", on: app.buttons["確認借用"].firstMatch)
        try recorder.change(from: "borrowed", to: "folded") {
            try recorder.turnHinge(to: 0)
            XCTAssertTrue(app.buttons["歸還"].firstMatch.waitForExistence(timeout: 10), "Folding the phone leaves the page")
        }
        try recorder.turnHinge(to: 180)
        try recorder.change(from: "borrowed", to: "half") { try recorder.turnHinge(to: 110) }
        try recorder.turnHinge(to: 180)
        try recorder.change(from: "borrowed", to: "upright") { try recorder.turn(isWide: false) }
        try recorder.turnHinge(to: 0)
        try recorder.change(from: "folded", to: "sideways") { try recorder.turn(isWide: true) }
        try recorder.turn(isWide: false)
        try recorder.finish()

        // Whoever goes to another one on the large display stays at that one.
        try recorder.turnHinge(to: 180)
        row("三腳架").tap()
        try recorder.turnHinge(to: 0)
        let borrow = app.buttons["借用"].firstMatch
        XCTAssertTrue(borrow.waitForExistence(timeout: 10) && borrow.isHittable, "Folding the phone leaves the page")
    }

    /// 「歸還」 asks nothing, so one tap brings back all that was written.
    func testTakingBackAReturn() throws {
        let app = try openForm("equipment-loan-returned")
        app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "選填")).firstMatch.write("看月全食")
        app.buttons["確認借用"].firstMatch.tap()
        let purpose = text("看月全食", in: app)
        XCTAssertTrue(purpose.waitForExistence(timeout: 10), "What it is for")
        app.buttons["歸還"].firstMatch.tap()
        XCTAssertTrue(purpose.waitForNonExistence(timeout: 5), "It is given back")
        let undo = app.buttons["還原歸還"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "The button")
        undo.tap()
        XCTAssertTrue(purpose.waitForExistence(timeout: 5), "What it is for is there again")
    }

    /// What is fetched on a later day is not out yet: there is nothing to give back, and it can be cancelled.
    func testBookingForLater() throws {
        let app = try openForm("equipment-loan-booked")
        app.datePickers.firstMatch.buttons.firstMatch.tap()
        let day = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "3月15日")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 5), "The calendar")
        day.tap()
        // The calendar stays open after a choice. A tap beside it closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        XCTAssertTrue(app.buttons["DatePicker.NextMonth"].firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["確認借用"].firstMatch.tap()
        let cancel = app.buttons["取消預約"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "It can be cancelled")
        XCTAssertTrue(text("預約中", in: app).exists, "Its state")
        XCTAssertFalse(app.buttons["歸還"].exists, "Nobody has it yet")
        cancel.tap()
        XCTAssertTrue(text("要取消這筆預約嗎？", in: app).waitForExistence(timeout: 5), "It asks")
        app.buttons.matching(NSPredicate(format: "label == %@", "取消預約")).onTop.tap()
        XCTAssertTrue(app.buttons["借用"].firstMatch.waitForExistence(timeout: 5), "It can be borrowed again")
    }

    /// What is borrowed is no longer free and leaves a list that shows only what is. Its page stays.
    func testBorrowingFromAFilteredList() throws {
        let app = try openForm("equipment-loan-filtered", onlyAvailable: true)
        app.buttons["確認借用"].firstMatch.tap()
        let giveBack = app.buttons["歸還"].firstMatch
        XCTAssertTrue(giveBack.waitForExistence(timeout: 10), "The page closes when the thing leaves the list")
        XCTAssertFalse(giveBack.waitForNonExistence(timeout: 3), "The page closes when the thing leaves the list")
    }

    /// A filter that is on or off is a switch for some versions of iOS and a button for others.
    private func available(in app: XCUIApplication) -> XCUIElement {
        let both = [app.switches["可借用"].firstMatch, app.buttons["可借用"].firstMatch]
        return both.first(where: \.exists) ?? both[0]
    }

    /// The form of the telescope, without recording the way to it.
    private func openForm(_ name: String, onlyAvailable: Bool = false) throws -> XCUIApplication {
        let isWanted = try ScreenRecorder.isWanted("equipment-loan-borrow", in: "equipment-loan")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder(name, scene: "equipment-loan").app
        let telescope = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "天文望遠鏡")).firstMatch
        XCTAssertTrue(telescope.waitForExistence(timeout: 10), "The list")
        if onlyAvailable {
            available(in: app).tap()
            let lent = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "投影機")).firstMatch
            XCTAssertTrue(lent.waitForNonExistence(timeout: 10), "The filter")
        }
        telescope.tap()
        let borrow = app.buttons["借用"].firstMatch
        XCTAssertTrue(borrow.waitForExistence(timeout: 5), "The page of the telescope")
        borrow.tap()
        XCTAssertTrue(app.buttons["確認借用"].firstMatch.waitForExistence(timeout: 5), "The form")
        return app
    }

    private func text(_ words: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }
}
