import SpecRecorderTesting
import XCTest

/// What was just done can be taken back in the title bar.
@MainActor
final class UndoTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }
    private var undo: XCUIElement { app.buttons["還原移除"].firstMatch }
    /// In the menu, and the button itself when nothing is left to take back.
    private var again: XCUIElement { app.buttons["重做移除"].firstMatch }

    private func open(_ example: String, devices: [String]? = nil) throws {
        continueAfterFailure = false
        try skipUnlessWanted("undo-\(example)", in: "Undo", devices: devices)
        recorder = try ScreenRecorder("undo-\(example)-measured", scene: "Undo/\(example)")
    }

    private func delete(_ name: String) {
        let row = app.cells.containing(.staticText, identifier: name).firstMatch
        let button = app.buttons["刪除"].firstMatch
        XCTAssertTrue(row.pullAside(by: -150, until: button), "The button behind the row")
        button.tap()
    }

    /// The page opens with one thing to take back. A second one comes on top of it.
    func testOneAfterTheOther() throws {
        try open("list")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let row = app.staticTexts["露營燈"].firstMatch
        delete("露營燈")
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "The row is gone")
        undo.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The last one is back")
        XCTAssertTrue(undo.exists, "The one before it can still be taken back")
        undo.tap()
        XCTAssertTrue(app.staticTexts["投影機"].waitForExistence(timeout: 5), "So is the first one")
        XCTAssertTrue(again.waitForExistence(timeout: 5), "It stays")
    }

    /// As in Pages a long press opens a menu that does it again. Where nothing is left to take back, a tap does too.
    func testDoingAgainWithTheButton() throws {
        try open("list", devices: ["ipad", "duo-folded"])
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let (first, last) = (app.staticTexts["投影機"].firstMatch, app.staticTexts["露營燈"].firstMatch)
        delete("露營燈")
        XCTAssertTrue(last.waitForNonExistence(timeout: 5), "The row is gone")
        undo.tap()
        XCTAssertTrue(last.waitForExistence(timeout: 5), "A tap takes it back")
        XCTAssertFalse(again.exists, "A tap opens no menu")
        undo.press(forDuration: 1)
        XCTAssertTrue(again.waitForExistence(timeout: 5), "A long press opens the menu")
        again.tap()
        XCTAssertTrue(last.waitForNonExistence(timeout: 5), "It is done again")
        undo.tap()
        XCTAssertTrue(last.waitForExistence(timeout: 5), "And taken back")
        undo.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5), "So is the first one")
        XCTAssertTrue(again.waitForExistence(timeout: 5) && again.isEnabled, "What was taken back can be done again")
        again.tap()
        pause(1)
        // What is in the menu that opened has the name of the button, and lies on top.
        app.buttons.matching(identifier: "重做移除").onTop.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5), "The first one is done again first")
        XCTAssertTrue(last.exists, "Only that one")
        XCTAssertTrue(undo.waitForExistence(timeout: 5) && undo.isEnabled, "And the button takes it back")
    }

    /// On the page people land on when the one they did it on closes.
    func testOnThePageOneLandsOn() throws {
        try open("list")
        app.staticTexts["露營燈"].firstMatch.tap()
        let remove = app.buttons["從喜好項目中移除"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        remove.tap()
        XCTAssertTrue(app.staticTexts["露營燈"].waitForNonExistence(timeout: 10), "The row is gone")
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "The button on the page before")
        undo.tap()
        XCTAssertTrue(app.staticTexts["露營燈"].waitForExistence(timeout: 5), "It is back")
    }

    /// As in Notes it comes before 分享, on glass of its own. When nothing is left to take back it stays, so that 分享 does
    /// not move under the finger: on a folded iPhone Duo the buttons stand below each other.
    func testBesideOtherButtons() throws {
        try open("detail", devices: ["ipad", "duo-folded"])
        let undo = app.buttons["還原歸還"].firstMatch
        let share = app.button(beginningWith: "分享")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let (before, place) = (share.frame, undo.frame)
        let isApart = place.maxX + 8 < before.minX || place.maxY + 8 < before.minY
        XCTAssertTrue(isApart, "Before the other one, and apart from it: \(place), \(before)")
        XCTAssertEqual(undo.value as? String, share.value as? String, "It reads as the other one does")
        func says(_ words: String) -> Bool {
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.exists
        }
        XCTAssertTrue(becomesTrue { says("已歸還") } && !says("借出中"), "The page says what was done: \(app.debugDescription)")
        undo.tap()
        let again = app.buttons["重做歸還"].firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 5), "It stays")
        for (now, was) in [(again.frame, place), (share.frame, before)] {
            XCTAssertEqual(now.midX, was.midX, accuracy: 1, "Both stay where they are")
            XCTAssertEqual(now.midY, was.midY, accuracy: 1, "Both stay where they are")
        }
        XCTAssertTrue(becomesTrue { says("借出中") && !says("已歸還") }, "The page says what was taken back: \(app.debugDescription)")
    }

    /// While there is something to take back the page is the first responder, for the shake. That alone brought the
    /// keyboard with a menu, `undo-redo`, where nobody can write.
    func testNoKeyboardWhereNobodyWrites() throws {
        try open("list", devices: ["ipad"])
        // Each place tells for itself, from a new start, because the keyboard stays once it is there.
        continueAfterFailure = true
        func startAgain(_ scene: String) throws {
            app.terminate()
            try recorder.restart(scene: scene)
        }
        func checkKeyboard(with place: String) {
            let comes = app.keyboards.firstMatch.waitForExistence(timeout: 3)
            print("UNDO \(place): keyboard \(comes)")
            XCTAssertFalse(comes, "A keyboard with \(place)")
            // The row of iPad that stands above the keyboard, or alone at the lower edge.
            let row = app.descendants(matching: .any)["SystemInputAssistantView"].firstMatch
            XCTAssertFalse(row.exists, "The row above a keyboard with \(place): \(row.frame)")
        }

        XCTAssertTrue(undo.waitForExistence(timeout: 20), "The button")
        undo.tap()
        XCTAssertTrue(again.waitForExistence(timeout: 5), "It can be done again")
        again.tap()
        checkKeyboard(with: "the menu of the button")
        app.buttons.matching(identifier: "重做移除").onTop.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "That was no menu: \(app.debugDescription)")

        try startAgain("Undo/list")
        XCTAssertTrue(undo.waitForExistence(timeout: 20), "The button")
        app.staticTexts["三腳架"].firstMatch.press(forDuration: 1)
        XCTAssertTrue(app.buttons["移除"].firstMatch.waitForExistence(timeout: 5), "The menu of a row: \(app.debugDescription)")
        checkKeyboard(with: "the menu of a row")

        try startAgain("Undo/detail")
        let share = app.button(beginningWith: "分享")
        XCTAssertTrue(app.buttons["還原歸還"].firstMatch.waitForExistence(timeout: 20), "The button")
        share.tap()
        let sharing = app.otherElements["ActivityListView"].firstMatch
        XCTAssertTrue(sharing.waitForExistence(timeout: 10) || !share.isHittable, "分享 opens nothing: \(app.debugDescription)")
        checkKeyboard(with: "分享")

        try startAgain("List/reports")
        let edit = app.buttons["編輯"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 20), "The reports: \(app.debugDescription)")
        edit.tap()
        app.row("大門關不緊").tap()
        app.buttons["標示為已處理"].firstMatch.tap()
        XCTAssertTrue(app.buttons["還原標示"].firstMatch.waitForExistence(timeout: 5), "The button: \(app.debugDescription)")
        app.buttons["更多"].firstMatch.tap()
        let order = app.button(beginningWith: "通報時間")
        XCTAssertTrue(order.waitForExistence(timeout: 5), "The menu of 更多: \(app.debugDescription)")
        checkKeyboard(with: "更多")

        try startAgain("equipment-loan")
        let lent = app.row("投影機")
        XCTAssertTrue(lent.waitForExistence(timeout: 20), "The list: \(app.debugDescription)")
        lent.tap()
        let giveBack = app.buttons["歸還"].firstMatch
        XCTAssertTrue(giveBack.waitForExistence(timeout: 10), "The page: \(app.debugDescription)")
        giveBack.tap()
        XCTAssertTrue(app.buttons["還原歸還"].firstMatch.waitForExistence(timeout: 5), "The button: \(app.debugDescription)")
        app.buttons["借用"].firstMatch.tap()
        XCTAssertTrue(app.buttons["確認借用"].firstMatch.waitForExistence(timeout: 5), "The form: \(app.debugDescription)")
        checkKeyboard(with: "a sheet")
    }

    /// iOS takes the title bar away during a search, unless the page asks for it.
    func testWhileSearching() throws {
        try open("searching")
        for example in ["Undo/searching-ios", "Undo/searching"] {
            try recorder.restart(scene: example)
            let field = app.searchFields["搜尋喜好項目"].firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.write("燈")
            let row = app.staticTexts["露營燈"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5), "What was found")
            delete("露營燈")
            let isShown = undo.waitForExistence(timeout: 3) && undo.isHittable
            let bars = app.navigationBars.allElementsBoundByIndex.map(\.frame)
            print("UNDO \(example): \(isShown), keyboard \(app.keyboards.firstMatch.exists), bars \(bars)")
            guard example == "Undo/searching" else { continue }
            XCTAssertTrue(isShown, "The button during a search")
            undo.tap()
            XCTAssertTrue(row.waitForExistence(timeout: 5), "It is back among what was found")
        }
        // While somebody writes a shake takes back the letters. Afterwards it is about the page again.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["取消", "關閉"])).firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "The search is over")
        takeBackByShaking("投影機")
    }

    /// What is done in a sheet is taken back there too. The first shake on a phone is for a page: in a sheet iOS does
    /// not show its introduction, and takes nothing back either.
    func testShakingInASheet() throws {
        try open("sheet")
        try recorder.restart(scene: "Undo/list")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        takeBackByShaking("投影機")
        try recorder.restart(scene: "Undo/sheet")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        takeBackByShaking("無線麥克風")
        // Now it is as it was when the sheet opened.
        app.cancel()
        let sheet = app.navigationBars["借用清單"].firstMatch
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "It asks although nothing would be lost")
    }

    /// A swipe is not the only way. With the largest text iOS leaves the place of the last button empty: iosfaults-swipe-largest.
    func testTakenOutByALongPress() throws {
        try open("sheet")
        try recorder.restart(.largest)
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        // The page behind the sheet has the same row.
        let rows = app.staticTexts.matching(identifier: "三腳架"), count = rows.count
        let row = try XCTUnwrap(rows.allElementsBoundByIndex.last(where: \.isHittable), "A row of the sheet")
        row.press(forDuration: 1)
        let remove = app.buttons["移除"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "A long press does what a swipe does")
        remove.tap()
        XCTAssertTrue(becomesTrue { rows.count == count - 1 }, "The row is gone")
        undo.tap()
        XCTAssertTrue(becomesTrue { rows.count == count }, "It is back")
        let back = try XCTUnwrap(rows.allElementsBoundByIndex.last(where: \.isHittable), "The row that came back")
        let start = back.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = start.withOffset(CGVector(dx: -150, dy: 0))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        print("UNDO largest text, a button behind the row: \(app.buttons["刪除"].firstMatch.waitForExistence(timeout: 3))")
    }

    /// Only what was taken out comes back, each one behind what it stood behind. How the list was sorted after that stays.
    func testSortedRowsStayWhenOthersComeBack() throws {
        continueAfterFailure = false
        try skipUnlessWanted("list-edit", in: "List")
        recorder = try ScreenRecorder("undo-sorted-test", scene: "List/edit")
        func order(of names: [String]) -> [String] {
            names.map { (name: $0, top: app.staticTexts[$0].firstMatch.frame.minY) }.sorted { $0.top < $1.top }.map(\.name)
        }
        // 露營燈 and 無線麥克風 are chosen when the page opens.
        let remove = app.buttons["從喜好項目中移除"].firstMatch, gone = app.staticTexts["露營燈"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 20), app.debugDescription)
        remove.tap()
        XCTAssertTrue(gone.waitForNonExistence(timeout: 5), "The chosen rows are still there")
        let left = ["補光燈", "三腳架", "投影機", "充電電鑽"]
        // Now and then iOS does not take the first finger, as in `RowsTests`.
        for _ in 1...3 where order(of: left) != left {
            let grip = app.button(beginningWith: "重新排列補光燈")
            let start = grip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let end = start.withOffset(CGVector(dx: 0, dy: app.row("三腳架").frame.minY + 10 - grip.frame.midY))
            start.press(forDuration: 0.6, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.6)
            _ = becomesTrue { order(of: left) == left }
        }
        XCTAssertEqual(order(of: left), left, "The last row is now the first")
        undo.tap()
        XCTAssertTrue(gone.waitForExistence(timeout: 5), "It is back")
        let all = ["補光燈", "三腳架", "露營燈", "投影機", "無線麥克風", "充電電鑽"]
        _ = becomesTrue { order(of: all) == all }
        XCTAssertEqual(order(of: all), all, "The rows do not stand where somebody put them")
    }

    /// What is removed once more is not chosen any more, though nobody took its tick away.
    func testWhatIsRemovedAgainIsNotChosen() throws {
        continueAfterFailure = false
        try skipUnlessWanted("list-edit", in: "List")
        recorder = try ScreenRecorder("undo-chosen-test", scene: "List/edit")
        // 露營燈 and 無線麥克風 are chosen when the page opens.
        let remove = app.buttons["從喜好項目中移除"].firstMatch, gone = app.staticTexts["露營燈"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 20), app.debugDescription)
        remove.tap()
        XCTAssertTrue(gone.waitForNonExistence(timeout: 5), "The chosen rows are still there")
        XCTAssertFalse(remove.isEnabled, "What is gone is still chosen")
        undo.tap()
        XCTAssertTrue(gone.waitForExistence(timeout: 5), "It is back")
        app.buttons["全選"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["已選取6件"].waitForExistence(timeout: 5), app.debugDescription)
        again.tap()
        pause(1)
        app.buttons.matching(identifier: "重做移除").onTop.tap()
        XCTAssertTrue(gone.waitForNonExistence(timeout: 5), "It is removed again")
        XCTAssertTrue(app.navigationBars["已選取4件"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["取消全選"].exists, "All that is left is chosen")
    }

    /// iOS takes back the same as the button, as long as the button is there, and does it again. Three fingers go the same
    /// way in iOS, but a test has only two.
    func testTakingBackWithoutTheButton() throws {
        try open("list")
        // Each way tells for itself whether it works.
        continueAfterFailure = true
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let (first, last) = (app.staticTexts["投影機"].firstMatch, app.staticTexts["露營燈"].firstMatch)

        app.buttons["借用中"].firstMatch.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "Another page")
        app.typeKey("z", modifierFlags: .command)
        app.buttons["喜好項目"].firstMatch.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "What was done on this page is not taken back on another")
        XCTAssertFalse(first.exists, "Nothing came back")

        delete("露營燈")
        XCTAssertTrue(last.waitForNonExistence(timeout: 5), "The row is gone")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(last.waitForExistence(timeout: 5), "⌘Z takes back the last one")
        XCTAssertFalse(first.exists, "Only that one")

        // To scroll a list closes a keyboard. What listens for the shake is none.
        app.window.swipeUp()
        app.window.swipeDown()
        takeBackByShaking("投影機")
        XCTAssertTrue(again.waitForExistence(timeout: 5), "It stays")

        // Now everything can be done again, in the order it was done in.
        shake()
        let question = app.alerts.firstMatch
        guard question.waitForExistence(timeout: 5) else { return XCTFail("iOS asks after a shake") }
        print("UNDO \(question.label), \(question.buttons.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(question.label, "重做移除", "It names what was taken back")
        question.buttons["重做"].firstMatch.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5), "A shake does it again")
        XCTAssertTrue(last.exists, "Only that one")
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(last.waitForNonExistence(timeout: 5), "⇧⌘Z does the other one again")
        XCTAssertTrue(undo.isEnabled, "And the button takes it back")
    }

    private func takeBackByShaking(_ name: String) {
        // The page behind a sheet has the same row, and a test sees that one too, but nobody can tap it.
        let rows = app.staticTexts.matching(identifier: name)
        func isThere() -> Bool { rows.allElementsBoundByIndex.contains(where: \.isHittable) }
        XCTAssertTrue(becomesTrue { !isThere() }, "The row is gone")
        shake()
        let question = app.alerts.firstMatch
        guard question.waitForExistence(timeout: 5) else { return XCTFail("iOS asks after a shake") }
        print("UNDO \(question.label), \(question.buttons.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(question.label, "還原移除", "It names what the button names")
        question.buttons["還原"].firstMatch.tap()
        let introduction = app.buttons["OK"].firstMatch
        var isBack = becomesTrue(every: 0.25) { isThere() }
        if !isBack, introduction.exists {
            // Once on each phone iOS first shows what three fingers can do, and has taken nothing back yet.
            introduction.tap()
            isBack = becomesTrue(every: 0.25) { isThere() }
            print("UNDO the introduction of iOS is closed, back: \(isBack)")
            guard isBack else { return takeBackByShaking(name) }
        }
        XCTAssertTrue(isBack, "A shake takes it back")
    }

    /// What the menu of the simulator does for a shake.
    private func shake() {
        let name = CFNotificationName("com.apple.UIKit.SimulatorShake" as CFString)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, nil, nil, true)
    }
}
