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
        allowSlowEnd()
        let recorder = try ScreenRecorder.flow("equipment-loan-borrow", product: "equipment-loan")
        let app = recorder.app
        try recorder.shoot("list")
        let isBesideItem = app.collectionViews.firstMatch.frame.width < app.window.frame.width * 0.8
        // On an open iPhone Duo its name is only on the page, not in the title bar.
        XCTAssertEqual(app.buttons["借用"].exists, isBesideItem, "Only beside the list the first one is open")
        try recorder.step(from: "list", to: "sort", on: app.buttons["更多"].firstMatch)

        try recorder.restart()
        try recorder.step(from: "list", to: "available", on: available(in: app))
        try recorder.step(from: "available", to: "places", on: app.buttons["取件地點"].firstMatch)
        try recorder.step(from: "places", to: "filtered", on: app.buttons["圖書室"].firstMatch)

        try recorder.restart()
        let telescope = app.row("天文望遠鏡")
        try recorder.step(from: "list", to: "detail", on: telescope)
        try recorder.step(from: "detail", to: "form", on: app.buttons["借用"].firstMatch)
        let purpose = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "選填")).firstMatch
        try recorder.step(from: "form", to: "purpose", on: purpose) {
            $0.write("看月全食")
            // The first clear button after a Mac has started is there up to two seconds before iOS draws its symbol.
            self.pause(3)
        }
        let bar = app.navigationBars["借用天文望遠鏡"].firstMatch
        let discard = app.buttons["捨棄所作更動"].firstMatch
        app.pullDown(bar)
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "Nothing asks when the sheet is pulled down")
        app.closeQuestion()
        XCTAssertTrue(bar.isHittable, "What was filled in is gone after the sheet was pulled down")
        // The only picture of the question after this button. `sheet-next-page` has the one after a pull.
        try recorder.step(from: "purpose", to: "leaving", on: app.buttons.matching(identifier: "取消").onTop)
        XCTAssertTrue(discard.exists, "The cancel button does not ask")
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
        allowSlowEnd()
        let recorder = try ScreenRecorder.flow("equipment-loan-fold", product: "equipment-loan")
        let app = recorder.app
        let purpose = app.textFields.matching(NSPredicate(format: "label == %@ OR placeholderValue == %@", "用途", "選填")).firstMatch
        let end = CGVector(dx: 0.97, dy: 0.5)
        try recorder.turnHinge(to: 0)
        try recorder.restart()
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "detail", on: app.row("天文望遠鏡"))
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
        app.row("三腳架").tap()
        try recorder.turnHinge(to: 0)
        let borrow = app.buttons["借用"].firstMatch
        XCTAssertTrue(borrow.waitForExistence(timeout: 10) && borrow.isHittable, "Folding the phone leaves the page")
    }

    /// The page that opened by itself beside the list, and what somebody has filled in there.
    func testFoldingKeepsWhatIsOpen() throws {
        try skipUnlessWanted("equipment-loan-borrow", in: "equipment-loan", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("equipment-loan-begun", scene: "equipment-loan"), app = recorder.app
        let borrow = app.buttons["借用"].firstMatch
        XCTAssertTrue(borrow.waitForExistence(timeout: 20), "Nothing is open beside the list: \(app.debugDescription)")
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(becomesTrue(every: 0.5) { borrow.exists && borrow.isHittable }, "The page is gone: \(app.debugDescription)")
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(becomesTrue(every: 0.5) { borrow.exists && borrow.isHittable }, "The page is gone: \(app.debugDescription)")
        borrow.tap()
        let confirm = app.buttons["確認借用"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), app.debugDescription)
        let purpose = app.textFields.matching(NSPredicate(format: "label == %@ OR placeholderValue == %@", "用途", "選填")).firstMatch
        purpose.write("夜拍")
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(becomesTrue(every: 0.5) { confirm.isHittable }, "Folding the phone closes the form: \(app.debugDescription)")
        XCTAssertEqual(purpose.value as? String, "夜拍", "What was written is gone")
        confirm.tap()
        let giveBack = app.buttons["歸還"].firstMatch
        XCTAssertTrue(becomesTrue(every: 0.5) { giveBack.isHittable }, "The page of what was borrowed is gone: \(app.debugDescription)")
    }

    /// Nothing is left of a list on a folded phone, and then somebody opens it. As soon as there is something again, its first
    /// one is open beside it.
    func testFirstOneOpensWhenTheListFills() throws {
        try skipUnlessWanted("equipment-loan-borrow", in: "equipment-loan", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("equipment-loan-filled", scene: "equipment-loan"), app = recorder.app
        try recorder.turnHinge(to: 0)
        try recorder.restart()
        XCTAssertTrue(app.row("三腳架").waitForExistence(timeout: 20), app.debugDescription)
        available(in: app).tap()
        app.buttons["取件地點"].firstMatch.tap()
        let place = app.buttons["木工坊"].firstMatch, clear = app.buttons["移除過濾條件"].firstMatch
        XCTAssertTrue(place.waitForExistence(timeout: 5), app.debugDescription)
        place.tap()
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "The drill is being repaired: \(app.debugDescription)")
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(app.staticTexts["未選取器材"].waitForExistence(timeout: 10), app.debugDescription)
        clear.tap()
        XCTAssertTrue(app.buttons["借用"].firstMatch.waitForExistence(timeout: 10), "Nothing is open beside the list: \(app.debugDescription)")
    }

    /// What opens by itself beside the list takes the keyboard from nobody who is searching. Whether iOS leaves it there when the
    /// phone is opened shows a page that does nothing with it.
    func testOpeningThePhoneKeepsTheKeyboard() throws {
        try skipUnlessWanted("equipment-loan-borrow", in: "equipment-loan", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("equipment-loan-searched", scene: "equipment-loan"), app = recorder.app
        func keepsKeyboard(_ scene: String) throws -> Bool {
            try recorder.turnHinge(to: 0)
            try recorder.restart(scene: scene)
            app.search.startWriting()
            app.searchFields.firstMatch.write("補光燈")
            XCTAssertTrue(app.keyboards.firstMatch.exists, app.debugDescription)
            try recorder.turnHinge(to: 180)
            pause(3)
            return app.keyboards.firstMatch.exists
        }
        let isKeptByIOS = try keepsKeyboard("Search/scopes-beside"), isKept = try keepsKeyboard("equipment-loan")
        print("KEYBOARD iOS keeps it: \(isKeptByIOS), the app keeps it: \(isKept)")
        XCTAssertTrue(app.row("補光燈").exists, "The search is gone: \(app.debugDescription)")
        XCTAssertTrue(isKept || !isKeptByIOS, "The app takes the keyboard away")
        // Whoever taps the row wants to see its page, also when it is open already.
        if !isKept { app.searchFields.firstMatch.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        app.row("補光燈").tap()
        XCTAssertTrue(becomesTrue(every: 0.5) { !app.keyboards.firstMatch.exists }, "The keyboard covers the page that somebody asked for")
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
        app.choose(day: "3月15日", of: 0)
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
        try skipUnlessWanted("equipment-loan-borrow", in: "equipment-loan")
        let app = try ScreenRecorder(name, scene: "equipment-loan").app
        let telescope = app.row("天文望遠鏡")
        XCTAssertTrue(telescope.waitForExistence(timeout: 10), "The list")
        if onlyAvailable {
            available(in: app).tap()
            let lent = app.row("投影機")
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
