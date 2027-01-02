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
        try skipUnlessWanted("navigationbar-split", in: "NavigationBar", devices: ["ipad", "duo"])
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
        try fold(recorder, from: "三腳架", around: hoursOfFirst(in: recorder.app))
    }

    /// As in Contacts, where another list has been chosen: `wide-contacts-list-chosen`.
    func testAnotherGroupOpensNothing() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["ipad", "duo"], iphone: false)
        let app = try ScreenRecorder("list-middle-group", scene: "List/middle").app
        expectFirstRow(in: app)
        choose(group: "借出中", in: app)
        XCTAssertTrue(app.staticTexts["未選取器材"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(hoursOfFirst(in: app).exists, "What was open is still there")
    }

    /// While a question opens or goes, SwiftUI says for a moment that the rows stand in no list. They lost the room for their
    /// dot, and a name that needs three lines beside it had two from then on.
    func testAQuestionMovesNoRow() throws {
        try skipUnlessWanted("list-reports", in: "List", devices: ["ipad"], iphone: false)
        let app = try ScreenRecorder("list-reports-question", scene: "List/reports").app
        let row = app.row("投影機開不了"), delete = app.buttons.matching(identifier: "刪除通報")
        XCTAssertTrue(delete.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        let height = row.frame.height
        delete.firstMatch.tap()
        pause(1)
        delete.onTop.tap()
        XCTAssertTrue(app.staticTexts["未選取通報"].firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        pause(1)
        XCTAssertEqual(row.frame.height, height, accuracy: 0.5, "The row has another height than before the question")
    }

    /// When choosing is over iOS empties the selection. Nobody has closed the page beside the list: it stays, and its row
    /// is marked again. Where the list is alone, it stays too. Another group ends the choosing, because nobody sees any more
    /// what they chose. And what opened by itself is unread until somebody taps it.
    func testOpenRowStaysWhenChoosingIsOver() throws {
        try skipUnlessWanted("list-reports", in: "List", devices: ["ipad", "duo"])
        let recorder = try ScreenRecorder("list-reports-chosen", scene: "List/reports"), app = recorder.app
        let device = ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone"
        let page = app.staticTexts["水滴在小說那一排的書架上，先用水桶接著。"].firstMatch
        let edit = app.buttons["編輯"].firstMatch
        XCTAssertTrue((device == "iphone" ? edit : page).waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(isUnread("冷氣在滴水", in: app), "It opened by itself, and nobody has read it")
        edit.tap()
        app.row("大門關不緊").tap()
        XCTAssertTrue(app.navigationBars["已選取1件"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["標示為已處理"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["全部通報"].waitForExistence(timeout: 5), app.debugDescription)
        guard device != "iphone" else {
            pause(1)
            XCTAssertTrue(app.row("大門關不緊").isHittable, app.debugDescription)
            return XCTAssertFalse(app.staticTexts["未選取通報"].exists, "An empty page lies on the list")
        }
        XCTAssertTrue(page.exists, "The page of the open row closes when choosing is over")
        let isMarked = NSPredicate(format: "isSelected == true")
        let marked = XCTNSPredicateExpectation(predicate: isMarked, object: app.row("冷氣在滴水"))
        XCTAssertEqual(XCTWaiter().wait(for: [marked], timeout: 10), .completed, "The row of the open page is not marked")
        XCTAssertTrue(isUnread("冷氣在滴水", in: app), "Nobody has tapped it yet, only chosen another row")
        if device == "duo" { try fold(recorder, from: "冷氣在滴水", around: page) } else { app.row("冷氣在滴水").tap() }
        XCTAssertTrue(becomesTrue { !isUnread("冷氣在滴水", in: app) }, "Somebody has tapped it, though it was open already")
        app.row("樓梯的燈一直閃").tap()
        XCTAssertTrue(becomesTrue { !isUnread("樓梯的燈一直閃", in: app) }, "Somebody has opened it")
        XCTAssertTrue(isUnread("投影機開不了", in: app), "Nobody has opened that one")
        edit.tap()
        app.row("水管漏水").tap()
        XCTAssertTrue(app.navigationBars["已選取1件"].waitForExistence(timeout: 5), app.debugDescription)
        choose(group: "處理中", in: app)
        XCTAssertTrue(app.navigationBars["處理中"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.buttons["標示為已處理"].exists, "Somebody can change what they no longer see")
    }

    /// What was done to other reports before can be taken back after something was deleted, and brings nothing back that is
    /// gone.
    func testDeletingKeepsWhatCanBeTakenBack() throws {
        try skipUnlessWanted("list-reports", in: "List", devices: ["ipad"], iphone: false)
        let app = try ScreenRecorder("list-reports-taken-back", scene: "List/reports").app
        let marked = app.row("大門關不緊"), deleted = app.row("樓梯的燈一直閃")
        let says = { (words: String) in
            marked.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.exists
        }
        XCTAssertTrue(marked.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(says("還沒處理"), app.debugDescription)
        for (row, button) in [(marked, "標示為已處理"), (deleted, "刪除")] {
            app.buttons["編輯"].firstMatch.tap()
            row.tap()
            XCTAssertTrue(app.navigationBars["已選取1件"].waitForExistence(timeout: 5), app.debugDescription)
            app.buttons[button].firstMatch.tap()
            if row == marked { XCTAssertTrue(becomesTrue { says("已處理") }, app.debugDescription) }
        }
        XCTAssertTrue(app.staticTexts["要刪除1件通報嗎？"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons.matching(NSPredicate(format: "label == '刪除'")).onTop.tap()
        XCTAssertTrue(becomesTrue { !deleted.exists }, app.debugDescription)
        let undo = app.buttons["還原標示"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Deleting took the way back: \(app.debugDescription)")
        undo.tap()
        XCTAssertTrue(becomesTrue { says("還沒處理") }, app.debugDescription)
        XCTAssertFalse(deleted.exists, "What was deleted for good is back")
    }

    /// The same report is marked and then deleted, in the list and on its own page. Nothing is left to take back.
    func testNothingIsLeftOfWhatWasMarkedAndDeleted() throws {
        try skipUnlessWanted("list-reports", in: "List", devices: ["ipad"], iphone: false)
        let recorder = try ScreenRecorder("list-reports-marked-and-deleted", scene: "List/reports"), app = recorder.app
        for onItsPage in [false, true] {
            try recorder.restart()
            let row = app.row("大門關不緊"), undo = app.buttons["還原標示"].firstMatch
            func choose(_ button: String) {
                app.buttons["編輯"].firstMatch.tap()
                row.tap()
                XCTAssertTrue(app.navigationBars["已選取1件"].waitForExistence(timeout: 5), app.debugDescription)
                app.buttons[button].firstMatch.tap()
            }
            XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
            choose("標示為已處理")
            XCTAssertTrue(undo.waitForExistence(timeout: 5), app.debugDescription)
            if onItsPage {
                row.tap()
                let delete = app.buttons["刪除通報"].firstMatch
                XCTAssertTrue(delete.waitForExistence(timeout: 5), app.debugDescription)
                delete.tap()
                XCTAssertTrue(app.staticTexts["要刪除這筆通報嗎？"].waitForExistence(timeout: 5), app.debugDescription)
                app.buttons.matching(NSPredicate(format: "label == '刪除通報'")).onTop.tap()
            } else {
                choose("刪除")
                XCTAssertTrue(app.staticTexts["要刪除1件通報嗎？"].waitForExistence(timeout: 5), app.debugDescription)
                app.buttons.matching(NSPredicate(format: "label == '刪除'")).onTop.tap()
            }
            XCTAssertTrue(row.waitForNonExistence(timeout: 5), app.debugDescription)
            let grey = app.buttons["還原"].firstMatch
            XCTAssertTrue(grey.waitForExistence(timeout: 5), "On its page: \(onItsPage). \(app.debugDescription)")
            XCTAssertFalse(grey.isEnabled, "On its page: \(onItsPage). There is nothing to take back")
        }
    }

    /// While somebody chooses, a row can go without them: it is deleted on its page, or what was done to it is taken back
    /// and it leaves its group. What they then delete is only what they still see.
    func testRowsThatGoAreNotChosen() throws {
        try skipUnlessWanted("list-reports", in: "List", devices: ["ipad"], iphone: false)
        let recorder = try ScreenRecorder("list-reports-gone", scene: "List/reports"), app = recorder.app
        func tick(_ row: XCUIElement) {
            app.buttons["編輯"].firstMatch.tap()
            row.tap()
            XCTAssertTrue(app.navigationBars["已選取1件"].waitForExistence(timeout: 5), app.debugDescription)
        }
        func expectNothingChosen() {
            XCTAssertTrue(app.navigationBars["已選取1件"].waitForNonExistence(timeout: 5), "A row that is gone still counts")
            XCTAssertFalse(app.buttons["刪除"].firstMatch.isEnabled, "Somebody can delete what they no longer see")
        }
        let opened = app.row("冷氣在滴水"), delete = app.buttons.matching(identifier: "刪除通報")
        XCTAssertTrue(delete.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        tick(opened)
        delete.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["要刪除這筆通報嗎？"].waitForExistence(timeout: 5), app.debugDescription)
        delete.onTop.tap()
        XCTAssertTrue(opened.waitForNonExistence(timeout: 5), app.debugDescription)
        expectNothingChosen()

        try recorder.restart()
        let marked = app.row("大門關不緊"), undo = app.buttons["還原標示"].firstMatch
        XCTAssertTrue(marked.waitForExistence(timeout: 20), app.debugDescription)
        tick(marked)
        app.buttons["標示為已處理"].firstMatch.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5), app.debugDescription)
        choose(group: "已處理", in: app)
        XCTAssertTrue(app.navigationBars["已處理"].waitForExistence(timeout: 10), app.debugDescription)
        tick(marked)
        undo.tap()
        XCTAssertTrue(marked.waitForNonExistence(timeout: 5), app.debugDescription)
        expectNothingChosen()
    }

    /// What is done on the page of a thing shows in its row, beside the page and behind it. The page stays when its row leaves
    /// the group, so that it can be taken back there.
    func testGivingBackShowsInTheRow() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["ipad"], iphone: false)
        let recorder = try ScreenRecorder("list-middle-given-back", scene: "List/middle"), app = recorder.app
        let row = app.row("投影機"), giveBack = app.buttons["歸還"].firstMatch, borrow = app.buttons["借用"].firstMatch
        func says(_ words: String) -> Bool {
            row.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.exists
        }
        for scene in ["List/middle", "ContentState/kept"] {
            try recorder.restart(scene: scene)
            XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
            if scene == "List/middle" { choose(group: "借出中", in: app) }
            XCTAssertTrue(becomesTrue { row.isHittable && says("借出中") }, app.debugDescription)
            row.tap()
            XCTAssertTrue(giveBack.waitForExistence(timeout: 10), app.debugDescription)
            giveBack.tap()
            XCTAssertTrue(borrow.waitForExistence(timeout: 5), "\(scene): the page still says that somebody has it")
            XCTAssertFalse(giveBack.exists, "\(scene): it can be given back twice")
            if scene == "List/middle" {
                XCTAssertTrue(app.staticTexts["這裡沒有器材"].waitForExistence(timeout: 5), "It is still among what is lent out")
                choose(group: "全部器材", in: app)
            } else {
                app.back.tap()
            }
            XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
            XCTAssertTrue(becomesTrue { says("可借用") }, "\(scene): its row does not say so")
        }
    }

    /// The button that takes something back belongs to the thing that it was done to.
    func testTakingBackStaysWithItsPage() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["ipad"], iphone: false)
        let recorder = try ScreenRecorder("list-middle-another", scene: "List/middle"), app = recorder.app
        for scene in ["List/middle", "ItemRow/open"] {
            try recorder.restart(scene: scene)
            let row = app.row("投影機"), undo = app.buttons["還原歸還"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
            row.tap()
            let giveBack = app.buttons["歸還"].firstMatch
            XCTAssertTrue(giveBack.waitForExistence(timeout: 10), app.debugDescription)
            giveBack.tap()
            XCTAssertTrue(undo.waitForExistence(timeout: 5), app.debugDescription)
            app.row("露營燈").tap()
            XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "\(scene): nobody has given that one back")
        }
    }

    /// Whoever folds the phone while they choose rows stays on the page that is open, as always. Behind it is the list with what
    /// they chose, which they can still change, and both are there when they open the phone.
    func testChoosingGoesOnOnAFoldedPhone() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("list-reports-choosing", scene: "List/reports"), app = recorder.app
        let edit = app.buttons["編輯"].firstMatch, done = app.buttons["完成"].firstMatch
        let bar = app.navigationBars["已選取2件"].firstMatch, one = app.navigationBars["已選取1件"].firstMatch
        let row = app.row("水管漏水"), other = app.row("冷氣在滴水"), opened = app.row("大門關不緊")
        let page = app.staticTexts["要用力推才扣得上，晚上會被風吹開。"].firstMatch
        func choose() {
            edit.tap()
            row.tap()
            other.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 5), app.debugDescription)
        }
        func fold(_ when: String, on page: XCUIElement) throws {
            try recorder.turnHinge(to: 0)
            XCTAssertTrue(becomesTrue(every: 0.5) { page.exists && page.isHittable }, "\(when): \(app.debugDescription)")
        }
        func goBack(_ when: String) {
            app.back.tap()
            XCTAssertTrue(becomesTrue(every: 0.5) { row.isHittable }, "\(when), there is no list: \(app.debugDescription)")
            XCTAssertTrue(bar.exists, "\(when), nothing is chosen any more: \(app.debugDescription)")
            for chosen in [row, other] { chosen.tap() }
            XCTAssertTrue(bar.waitForNonExistence(timeout: 5) && !one.exists, "\(when), a row stays chosen: \(app.debugDescription)")
            for chosen in [row, other] { chosen.tap() }
            XCTAssertTrue(bar.waitForExistence(timeout: 5), app.debugDescription)
        }
        XCTAssertTrue(opened.waitForExistence(timeout: 20), app.debugDescription)
        opened.tap()
        XCTAssertTrue(page.waitForExistence(timeout: 5), app.debugDescription)
        choose()
        try fold("Folded", on: page)
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(page.waitForExistence(timeout: 5), "Another page is open than before: \(app.debugDescription)")
        XCTAssertTrue(bar.exists, "Opened again, nothing is chosen any more: \(app.debugDescription)")
        try fold("Folded again", on: page)
        goBack("Folded again")
        func finish(_ when: String) {
            done.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 5), app.debugDescription)
            opened.tap()
            XCTAssertTrue(
                becomesTrue(every: 0.5) { page.exists && page.isHittable }, "\(when), the row opens nothing: \(app.debugDescription)"
            )
        }
        finish("Folded again")

        // Begun on the small display, where nothing is open.
        app.back.tap()
        XCTAssertTrue(page.waitForNonExistence(timeout: 5), app.debugDescription)
        choose()
        try recorder.turnHinge(to: 180)
        try fold("Begun on the small display", on: app.staticTexts["水滴在小說那一排的書架上，先用水桶接著。"].firstMatch)
        goBack("Begun on the small display")
        finish("Begun on the small display")
    }

    /// Whoever opens a page on the large display and deletes it there has the list on the small one, and no empty page.
    func testDeletedPageLeavesTheListOnAFoldedPhone() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("list-reports-deleted", scene: "List/reports"), app = recorder.app
        let opened = app.row("大門關不緊"), row = app.row("水管漏水")
        XCTAssertTrue(opened.waitForExistence(timeout: 20), app.debugDescription)
        opened.tap()
        XCTAssertTrue(app.navigationBars["大門關不緊"].waitForExistence(timeout: 5), app.debugDescription)
        deletePage(in: app)
        XCTAssertTrue(app.staticTexts["未選取通報"].waitForExistence(timeout: 5), "Something is open, so this proves nothing")
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(becomesTrue(every: 0.5) { row.exists && row.isHittable }, "An empty page lies on the list: \(app.debugDescription)")
    }

    /// Whoever folds the phone while they choose, and deletes the page before or after that, has the list with what they chose.
    /// One tap takes it back.
    func testPageDeletedWhileChoosingLeavesWhatIsChosen() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["duo"], iphone: false)
        for isFoldedFirst in [true, false] {
            let recorder = try ScreenRecorder("list-reports-deleted-choosing", scene: "List/reports"), app = recorder.app
            let opened = app.row("大門關不緊"), row = app.row("水管漏水"), bar = app.navigationBars["已選取1件"].firstMatch
            XCTAssertTrue(opened.waitForExistence(timeout: 20), app.debugDescription)
            opened.tap()
            app.buttons["編輯"].firstMatch.tap()
            row.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 5), app.debugDescription)
            if !isFoldedFirst {
                deletePage(in: app)
                XCTAssertTrue(app.staticTexts["未選取通報"].waitForExistence(timeout: 5), "Something is open, so this proves nothing")
            }
            try recorder.turnHinge(to: 0)
            if isFoldedFirst { deletePage(in: app) }
            XCTAssertTrue(becomesTrue(every: 0.5) { row.exists && row.isHittable }, "An empty page lies on the list: \(app.debugDescription)")
            XCTAssertTrue(bar.exists, "Nothing is chosen any more: \(app.debugDescription)")
            row.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "The row stays chosen: \(app.debugDescription)")
            try recorder.turnHinge(to: 180)
        }
    }

    /// Trial: what the app hears from iOS and from the finger after the empty page has gone back, and what comes of it.
    func testTrialTapsAfterTheEmptyPage() throws {
        try skipUnlessWanted("list-reports", in: "List", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let file = URL(filePath: "/tmp/rows-log.txt")
        func now() -> String { String(format: "%.2f", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000)) }
        for (turn, wait) in [0, 0, 0, 0.3, 0, 0.6, 0, 1.2, 0, 3].enumerated() {
            let isFoldedFirst = turn % 4 != 3
            try? FileManager.default.removeItem(at: file)
            let recorder = try ScreenRecorder("list-reports-trial", scene: "List/reports"), app = recorder.app
            let opened = app.row("大門關不緊"), row = app.row("水管漏水"), bar = app.navigationBars["已選取1件"].firstMatch
            XCTAssertTrue(opened.waitForExistence(timeout: 20), app.debugDescription)
            opened.tap()
            app.buttons["編輯"].firstMatch.tap()
            row.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 5), app.debugDescription)
            if !isFoldedFirst { deletePage(in: app) }
            try recorder.turnHinge(to: 0)
            if isFoldedFirst { deletePage(in: app) }
            print("TURN \(now()) deleted")
            _ = becomesTrue(every: 0.05) { row.exists && row.isHittable }
            print("TURN \(now()) the row is there")
            pause(wait)
            row.tap()
            print("TURN \(now()) tapped")
            let first = bar.waitForNonExistence(timeout: 3)
            var second = first
            if !first {
                row.tap()
                print("TURN \(now()) tapped again")
                second = bar.waitForNonExistence(timeout: 3)
            }
            let said = (try? String(contentsOf: file, encoding: .utf8)) ?? "no log"
            print("TURN \(turn), folded first \(isFoldedFirst), waited \(wait): first tap \(first ? "takes it back" : "DOES NOTHING"), second \(second)")
            for line in said.split(separator: "\n").suffix(14) { print("LOG \(line)") }
            XCTAssertTrue(first, "Turn \(turn): the row stays chosen")
            try recorder.turnHinge(to: 180)
        }
    }

    /// Whoever taps a row on the large display stays on its page when they fold the phone.
    func testChosenPageStaysOnAFoldedPhone() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("list-middle-folded", scene: "List/middle"), app = recorder.app
        let row = app.row("露營燈"), page = app.buttons["借用"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
        row.tap()
        pause(1)
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(becomesTrue(every: 0.5) { page.exists && page.isHittable }, "The list lies on the page that was chosen")
        try recorder.turnHinge(to: 180)
        try recorder.restart()
        XCTAssertTrue(page.waitForExistence(timeout: 20), app.debugDescription)
        try fold(recorder, from: "三腳架", around: page)
    }

    /// Held upright an open iPhone Duo has room only for the page. Folded and opened again it has both, and iOS left the list out.
    func testListComesBackWhenThePhoneOpens() throws {
        try skipUnlessWanted("list-middle", in: "List", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("list-middle-upright", scene: "List/middle"), app = recorder.app
        for (scene, name) in [("List/middle", "投影機"), ("List/reports", "大門關不緊")] {
            try recorder.restart(scene: scene)
            let row = app.row(name)
            XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
            try recorder.turn(isWide: false)
            XCTAssertTrue(row.waitForNonExistence(timeout: 10), "\(scene): it has room upright too, so this proves nothing")
            try recorder.turnHinge(to: 0)
            for isWide in [true, false] { try recorder.turn(isWide: isWide) }
            try recorder.turnHinge(to: 180)
            XCTAssertTrue(becomesTrue(every: 0.5) { row.exists && row.isHittable }, "\(scene): the list is gone. \(app.debugDescription)")
            try recorder.turn(isWide: true)
        }
    }

    /// What is open stays, as in Contacts and Settings, also when it has opened by itself, as the page of this row. Behind it is
    /// the list.
    private func fold(_ recorder: ScreenRecorder, from name: String, around page: XCUIElement) throws {
        let app = recorder.app
        let row = app.row(name)
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(becomesTrue(every: 0.5) { page.exists && page.isHittable }, "The list lies on the page: \(app.debugDescription)")
        app.back.tap()
        XCTAssertTrue(becomesTrue(every: 0.5) { row.exists && row.isHittable }, "Behind the page is no list: \(app.debugDescription)")
        row.tap()
        XCTAssertTrue(page.waitForExistence(timeout: 5), app.debugDescription)
        for angle in [180.0, 0] { try recorder.turnHinge(to: angle) }
        XCTAssertTrue(becomesTrue(every: 0.5) { page.exists && page.isHittable }, "The list lies on the page that was chosen")
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(page.exists, "The page that was chosen is gone")
    }

    /// The button of a report's page, and the one of its question.
    private func deletePage(in app: XCUIApplication) {
        let delete = app.buttons.matching(identifier: "刪除通報")
        XCTAssertTrue(becomesTrue(every: 0.5) { delete.firstMatch.exists && delete.firstMatch.isHittable }, app.debugDescription)
        delete.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["要刪除這筆通報嗎？"].waitForExistence(timeout: 5), app.debugDescription)
        delete.onTop.tap()
    }

    private func isUnread(_ name: String, in app: XCUIApplication) -> Bool {
        app.row(name).descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '未讀'")).firstMatch.exists
    }

    /// In the first of three columns, which slides over the list.
    private func choose(group name: String, in app: XCUIApplication) {
        // The tag of a row in the list says the same. A row with nothing but its name is a button without a text in it.
        let group = app.collectionViews["側邊欄"].cells.containing(NSPredicate(format: "label == %@", name)).firstMatch
        if !group.exists || !group.isHittable {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "側邊欄")).firstMatch.tap()
        }
        XCTAssertTrue(group.waitForExistence(timeout: 10), app.debugDescription)
        pause(1)
        group.tap()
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
        let row = app.row("三腳架")
        XCTAssertTrue(row.waitForExistence(timeout: 20) && row.isHittable, app.debugDescription)
        XCTAssertFalse(hoursOfFirst(in: app).exists, "The page of the first row lies on the list")
    }
}
