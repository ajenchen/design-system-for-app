import SpecRecorderTesting
import XCTest

/// Walks through the flows of the list in Products/TeamWork/. The names of the screens are the names of the nodes
/// there.
@MainActor
final class WorkBrowseTests: XCTestCase {
    private var app: XCUIApplication!
    private var recorder: ScreenRecorder!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testFind() throws {
        recorder = try ScreenRecorder.flow("team-work-find", product: "team-work")
        app = recorder.app
        func typing(_ words: String) -> (XCUIElement) -> Void {
            { _ in
                self.app.search.startWriting()
                self.app.searchFields.firstMatch.typeText(words)
                self.waitForOlderItems()
            }
        }
        try recorder.shoot("list")
        let isWide = isWide
        try recorder.step(from: "list", to: "results", on: app.search, typing("登入"))
        try recorder.step(from: "results", to: "detail", on: row("登入後偶爾會跳回首頁"))

        // The keyboard leaves a space behind a word that it completes.
        for (words, screen) in [("125 ", "number"), ("發票", "no-results")] {
            try recorder.restart()
            try recorder.step(from: "list", to: screen, on: app.search, typing(words))
            // A search leaves the item beside it alone, as in Contacts.
            if isWide { XCTAssertTrue(opened.exists, "The search closes the item") }
        }

        try recorder.shootSettings(from: "list")

        try recorder.restart()
        try recorder.step(from: "list", to: "projects", on: wayToProjects) { _ in
            self.showProjects()
        }
        try recorder.step(from: "projects", to: "other", on: row("官網改版")) {
            $0.tap()
            XCTAssertTrue(self.row("結帳前先驗證手機").waitForExistence(timeout: 10))
            if isWide { XCTAssertTrue(self.app.staticTexts["未選取工作"].waitForExistence(timeout: 10)) }
        }
        try recorder.restart()
        showProjects()
        try recorder.step(from: "projects", to: "private", on: row("資料平台")) {
            $0.tap()
            XCTAssertTrue(self.app.staticTexts["只有專案的成員看得到"].waitForExistence(timeout: 10))
        }

        // Whoever looks at the projects and returns to the same one finds the list as it was.
        try recorder.restart()
        control("過濾條件").tap()
        condition("狀態").tap()
        row("完成", onTop: true).tap()
        app.back.tap()
        button("關閉").tap()
        XCTAssertTrue(row("登入可以用通行密鑰").waitForExistence(timeout: 10))
        showProjects()
        row("會員app").tap()
        XCTAssertTrue(row("登入可以用通行密鑰").waitForExistence(timeout: 10))
        let unfinished = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "驗證碼第二次寄送沒有收到"))
        XCTAssertFalse(unfinished.firstMatch.exists, "The filter is gone")

        try recorder.restart()
        showProjects()
        row("官網改版").tap()
        let first = row("結帳前先驗證手機")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        let isFree = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: first)
        XCTAssertEqual(XCTWaiter().wait(for: [isFree], timeout: 5), .completed, "The projects still lie on the items")
        try recorder.finish()
        try expectFirstUnread(isBesideList: isWide)
    }

    /// The app has opened the first item beside the list, and it stays unread until somebody taps it.
    private func expectFirstUnread(isBesideList: Bool) throws {
        try recorder.restart()
        XCTAssertEqual(opened.waitForExistence(timeout: 10), isBesideList, "Only beside the list it is open")
        guard isBesideList else { return }
        let first = row("驗證碼第二次寄送沒有收到")
        swipe(first, from: 0.3, by: 150, until: button("標示為未讀"))
        button("標示為未讀").tap()
        let unread = app.cells.containing(
            NSPredicate(format: "label CONTAINS '未讀' AND label CONTAINS '驗證碼第二次寄送沒有收到'")
        ).firstMatch
        XCTAssertTrue(unread.waitForExistence(timeout: 10), "The action did nothing, or the item is read before a tap")
        first.tap()
        XCTAssertTrue(unread.waitForNonExistence(timeout: 10), "It stays unread")
    }

    /// The bar of the item that the app opens by itself.
    private var opened: XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ AND value == %@", "標題", "驗證碼第二次寄送沒有收到")
        ).firstMatch
    }

    /// An item stands beside the list. Only while the list has rows.
    private var isWide: Bool { list.frame.width < app.window.frame.width * 0.8 }

    /// The button back, or beside the item the one that shows their column.
    private var wayToProjects: XCUIElement {
        let sidebar = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "側邊欄")).firstMatch
        return sidebar.waitForExistence(timeout: 3) ? sidebar : app.back
    }

    private func showProjects() {
        let other = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "官網改版")).firstMatch
        if !other.exists || !other.isHittable { wayToProjects.tap() }
        XCTAssertTrue(other.waitForExistence(timeout: 10))
    }

    func testFilter() throws {
        recorder = try ScreenRecorder.flow("team-work-filter", product: "team-work")
        app = recorder.app
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "conditions", on: control("過濾條件"))
        try recorder.step(from: "conditions", to: "statuses", on: condition("狀態"))
        try recorder.step(from: "statuses", to: "statuses-chosen", on: row("完成", onTop: true)) {
            $0.tap()
            self.row("等待上線", onTop: true).tap()
        }
        try recorder.change(from: "statuses-chosen", to: "with-statuses") {
            self.app.back.tap()
            XCTAssertTrue(self.button("移除過濾條件").waitForExistence(timeout: 10))
        }
        try recorder.step(from: "with-statuses", to: "only-ready", on: button("關閉"))
        try recorder.step(from: "only-ready", to: "locked", on: button("更多")) {
            $0.tap()
            XCTAssertFalse(self.control("顯示已完成").isEnabled)
        }

        try recorder.restart()
        control("過濾條件").tap()
        try recorder.step(from: "conditions", to: "people", on: condition("負責人"))
        app.back.tap()
        try recorder.step(from: "conditions", to: "parents", on: condition("上層工作")) {
            $0.tap()
            XCTAssertTrue(self.row("登入不用再記密碼", onTop: true).waitForExistence(timeout: 20))
        }
        try recorder.step(from: "parents", to: "parents-found", on: app.searchOnTop) {
            $0.startWriting()
            self.app.typeText("登入")
            // Beside the sheet the list has this item too. Only what was found has nothing between the title and the number.
            let found = NSPredicate(format: "label MATCHES %@", ".*登入後偶爾會跳回首頁.{1,3}MEM-125")
            let row = self.app.descendants(matching: .any).matching(found).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 20), "The search finds nothing")
        }

        try recorder.restart()
        control("過濾條件").tap()
        try recorder.step(from: "conditions", to: "editor", on: condition("更多過濾條件"))
        try recorder.step(from: "editor", to: "fields", on: button("加入過濾條件"))
        try recorder.step(from: "fields", to: "condition", on: choice("類型"))
        try recorder.step(from: "condition", to: "chosen", on: button("任務")) {
            $0.tap()
            self.button("需求").tap()
            self.app.back.tap()
            XCTAssertTrue(self.button("錯誤").waitForNonExistence(timeout: 10))
        }
        try recorder.change(from: "chosen", to: "counted") { self.app.back.tap() }
        try recorder.step(from: "counted", to: "filtered", on: button("關閉"))
        try recorder.step(from: "filtered", to: "nothing", on: app.search) {
            $0.startWriting()
            self.app.searchFields.firstMatch.typeText("寄")
            self.waitForOlderItems()
        }
        // The key of the keyboard that searches puts it away. Above the keyboard of an open iPhone Duo the field lies on
        // the button, because iOS does not count it in when it places what is in the middle of the list.
        if app.keyboards.firstMatch.exists { app.searchFields.firstMatch.typeText("\n") }
        _ = app.keyboards.firstMatch.waitForNonExistence(timeout: 10)
        button("移除過濾條件").tap()
        XCTAssertTrue(row("驗證碼第二次寄送沒有收到").waitForExistence(timeout: 10))

        try recorder.finish()
        try expectPageStaysWithoutItsRow()
    }

    /// An item that no longer fits the filter leaves the list. Its page stays.
    private func expectPageStaysWithoutItsRow() throws {
        try recorder.restart()
        control("過濾條件").tap()
        condition("狀態").tap()
        row("進行中", onTop: true).tap()
        app.back.tap()
        button("關閉").tap()
        XCTAssertTrue(cell("深色模式的圖表看不清楚").waitForNonExistence(timeout: 10), "The filter")
        row("驗證碼第二次寄送沒有收到").tap()
        XCTAssertTrue(opened.waitForExistence(timeout: 10))
        choice("狀態").tap()
        choice("等待確認").tap()
        let changed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '狀態' AND label CONTAINS '等待確認'")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 10), "The page closes when the item leaves the list")
        XCTAssertFalse(changed.waitForNonExistence(timeout: 3), "The page closes when the item leaves the list")
    }

    func testView() throws {
        let recorder = try ScreenRecorder.flow("team-work-view", product: "team-work")
        app = recorder.app
        try recorder.shoot("list")
        let done = cell("結帳頁在iPad直拿時按鈕被蓋住")
        XCTAssertFalse(done.exists, "A finished item is in the list before anybody asks for it")
        try recorder.step(from: "list", to: "more", on: button("更多"))
        try recorder.step(from: "more", to: "with-done", on: choice("顯示已完成")) {
            $0.tap()
            self.reach(done)
        }

        try recorder.restart()
        button("更多").tap()
        try recorder.step(from: "more", to: "groups", on: choice("分組方式")) {
            $0.tap()
            // On a slow Mac a menu that is still growing misses the tap.
            let people = self.app.buttons.matching(NSPredicate(format: "label BEGINSWITH '負責人'")).firstMatch
            if !people.waitForExistence(timeout: 5) { self.choice("分組方式").tap() }
            XCTAssertTrue(people.waitForExistence(timeout: 5))
        }
        try recorder.step(from: "groups", to: "by-person", on: choice("負責人"))

        try recorder.restart()
        button("更多").tap()
        try recorder.step(from: "more", to: "by-due", on: choice("期限"))
        expect("生日禮的通知寄了兩次", above: "驗證碼第二次寄送沒有收到", "What is due first does not stand first")
        try recorder.step(from: "by-due", to: "order", on: button("更多"))
        try recorder.step(from: "order", to: "turned", on: choice("期限"))
        expect("登入不用再記密碼", above: "個人資料可以換頭像", "The order is not turned round")
        try recorder.finish()
    }

    func testAct() throws {
        recorder = try ScreenRecorder.flow("team-work-act", product: "team-work")
        app = recorder.app
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "swiped", on: row("深色模式的圖表看不清楚"), showActions)
        // The accessibility audit of a screen closes the row again.
        try recorder.restart()
        showActions(row("深色模式的圖表看不清楚"))
        try recorder.step(from: "swiped", to: "mine", on: button("指派給我"))

        // Looking at a screen takes longer than the message stays, so do it again without looking.
        try recorder.restart()
        showActions(row("深色模式的圖表看不清楚"))
        button("指派給我").tap()
        try recorder.step(from: "mine", to: "undone", on: button("還原指派")) {
            $0.tap()
            // What changed last stands first. The item went there, and goes back to its place.
            self.expect(
                "驗證碼第二次寄送沒有收到", above: "深色模式的圖表看不清楚", "It still stands where the change has put it"
            )
        }
        for title in ["深色模式的圖表看不清楚", "會員卡可以放進手機"] {
            showActions(row(title))
            button("指派給我").tap()
            expect(title, above: "驗證碼第二次寄送沒有收到", "The change does not put it first")
        }
        expect("會員卡可以放進手機", above: "深色模式的圖表看不清楚", "What changed last does not stand first")
        // With an item only its own step is gone, and the one before it can still be taken back.
        swipe(row("會員卡可以放進手機"), from: 0.8, by: -150, until: button("刪除"))
        button("刪除").tap()
        XCTAssertTrue(app.staticTexts["子任務、留言和照片會一起刪除。此動作無法還原。"].waitForExistence(timeout: 10))
        app.buttons.matching(NSPredicate(format: "label == '刪除'")).onTop.tap()
        XCTAssertTrue(cell("會員卡可以放進手機").waitForNonExistence(timeout: 10), "It is still there")
        button("還原指派").tap()
        expect("驗證碼第二次寄送沒有收到", above: "深色模式的圖表看不清楚", "The step before it does not go back")

        try recorder.restart()
        showActions(row("深色模式的圖表看不清楚"))
        try recorder.step(from: "swiped", to: "asking", on: button("刪除")) {
            $0.tap()
            XCTAssertTrue(self.app.staticTexts["子任務、留言和照片會一起刪除。此動作無法還原。"].waitForExistence(timeout: 10))
        }

        try recorder.restart()
        let unread = row("深色模式的圖表看不清楚")
        try recorder.step(from: "list", to: "swiped-right", on: unread, showLeadingActions)
        try recorder.restart()
        showLeadingActions(unread)
        try recorder.step(from: "swiped-right", to: "read", on: button("標示為已讀"))

        try recorder.restart()
        let urgent = cell("忘記密碼的信要等十分鐘")
        reach(urgent)
        try recorder.step(from: "list", to: "menu", on: urgent) { $0.press(forDuration: 1) }
        try recorder.step(from: "menu", to: "module", on: button("改模組⋯")) {
            $0.tap()
            // The modules come from the server. The list behind never says 錢包.
            XCTAssertTrue(self.row("錢包").waitForExistence(timeout: 20))
        }
        try recorder.step(from: "module", to: "moved", on: row("密碼", onTop: true))

        try recorder.restart()
        try recorder.step(from: "list", to: "list-more", on: button("更多"))
        try recorder.step(from: "list-more", to: "editing", on: button("選取"))
        try recorder.step(from: "editing", to: "chosen", on: row("深色模式的圖表看不清楚"), choose)
        try recorder.step(from: "chosen", to: "people", on: button("指派"))
        try recorder.step(from: "people", to: "people-chosen", on: row("藍怡娜", onTop: true)) {
            $0.tap()
            self.row("魏廷安", onTop: true).tap()
        }
        try recorder.step(from: "people-chosen", to: "assigned", on: button("儲存")) {
            $0.tap()
            XCTAssertTrue(self.app.staticTexts["3件的負責人"].waitForNonExistence(timeout: 10))
            XCTAssertFalse(self.app.staticTexts["未選取工作"].exists, "The open item closes when choosing is over")
            guard self.isWide else { return }
            let isMarked = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: self.row("驗證碼第二次寄送沒有收到"))
            XCTAssertEqual(XCTWaiter().wait(for: [isMarked], timeout: 10), .completed, "The row of the open item is not marked")
        }

        try recorder.restart()
        button("更多").tap()
        button("選取").tap()
        choose(row("深色模式的圖表看不清楚"))
        try recorder.step(from: "chosen", to: "more", on: button("更多"))

        try recorder.restart()
        button("更多").tap()
        button("選取").tap()
        choose(row("深色模式的圖表看不清楚"))
        let inBar = button("刪除").frame
        try recorder.step(from: "chosen", to: "confirm", on: button("刪除"))
        try recorder.step(from: "confirm", to: "deleted", on: button("刪除", besides: inBar))
        XCTAssertFalse(cell("深色模式的圖表看不清楚").exists, "It is still there")
        try recorder.finish()
        try expectAnotherProjectEndsChoosing()
    }

    /// Beside the list people can go to another project while they choose. Nobody sees there what they have chosen.
    private func expectAnotherProjectEndsChoosing() throws {
        guard isWide else { return }
        try recorder.restart()
        button("更多").tap()
        button("選取").tap()
        choose(row("深色模式的圖表看不清楚"))
        showProjects()
        row("官網改版").tap()
        XCTAssertTrue(app.navigationBars["官網改版"].waitForExistence(timeout: 10), "It still counts what was chosen before")
        XCTAssertTrue(button("全選").waitForNonExistence(timeout: 5), "People still choose")
    }

    /// Not `swipeLeft()`: a swipe across the whole row already does the first action.
    private func showActions(_ row: XCUIElement) { swipe(row, from: 0.8, by: -150, until: button("指派給我")) }

    private func showLeadingActions(_ row: XCUIElement) { swipe(row, from: 0.3, by: 150, until: button("標示為已讀")) }

    /// On a slow Mac the app can take the swipe for a tap, and opens the item. Then the way begins again. On iPad the end
    /// of the list is on the screen and loads older items by itself. While they come in, a tap on an action does nothing.
    private func swipe(_ row: XCUIElement, from start: CGFloat, by distance: CGFloat, until action: XCUIElement) {
        for time in 1...3 {
            waitForOlderItems()
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: start, dy: 0.5))
            let end = start.withOffset(CGVector(dx: distance, dy: 0))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
            if action.waitForExistence(timeout: 5) { return }
            guard time < 3 else { break }
            XCTAssertNoThrow(try recorder.restart())
            _ = row.waitForExistence(timeout: 10)
        }
        XCTFail("The row does not show \(action)")
    }

    /// The button with this name in a question. The one that asked is still behind it and has the same name.
    private func button(_ label: String, besides place: CGRect) -> XCUIElement {
        let buttons = app.buttons.matching(NSPredicate(format: "label == %@", label))
        return buttons.allElementsBoundByIndex.first { !$0.frame.equalTo(place) } ?? buttons.firstMatch
    }

    func testStates() throws {
        let recorder = try ScreenRecorder.flow("team-work-states", product: "team-work/loading")
        app = recorder.app
        try recorder.shoot("loading")
        try recorder.change(from: "loading", to: "first-use") { try recorder.restart(scene: "team-work/empty") }
        try recorder.change(from: "loading", to: "forbidden") { try recorder.restart(scene: "team-work/forbidden") }
        try recorder.change(from: "loading", to: "failed") { try recorder.restart(scene: "team-work/failed") }
        XCTAssertFalse(button("新增工作").exists, "A new item would stand there as if it were all")
        try recorder.step(from: "failed", to: "retrying", on: button("再試一次"))
        try recorder.change(from: "loading", to: "offline") { try recorder.restart(scene: "team-work/offline") }
        let retry = app.buttons["再試一次"].firstMatch
        try recorder.step(from: "offline", to: "offline-search", on: app.search) {
            $0.startWriting()
            self.app.searchFields.firstMatch.typeText("寄")
            XCTAssertTrue(retry.waitForExistence(timeout: 20))
        }
        func reachEnd() throws {
            try recorder.restart(scene: "team-work/older-fails")
            for _ in 0..<8 where !retry.exists { list.swipeUp() }
            XCTAssertTrue(retry.waitForExistence(timeout: 20))
            // The row is higher now, and on an iPhone half of its button lies under the search, which takes the tap.
            list.swipeUp()
        }
        try recorder.change(from: "offline", to: "end-failed") { try reachEnd() }
        // The audit after a picture lays the list out anew. The row comes into view again, and so it tries again.
        try reachEnd()
        try recorder.step(from: "end-failed", to: "end-reached", on: retry) {
            $0.tap()
            XCTAssertTrue(retry.waitForNonExistence(timeout: 20))
            self.reach(self.cell("隱私權說明換成新版"))
            self.list.swipeUp()
        }
        try recorder.change(from: "loading", to: "closed") { try recorder.restart(scene: "team-work/closed") }
        try recorder.finish()
    }

    /// Waits until the rows have moved.
    private func expect(_ first: String, above second: String, _ message: String) {
        let (first, second) = (cell(first), cell(second))
        let end = Date.now.addingTimeInterval(10)
        while first.frame.minY > second.frame.minY, Date.now < end { RunLoop.current.run(until: .now + 0.5) }
        XCTAssertLessThan(first.frame.minY, second.frame.minY, message)
    }

    // MARK: Finding things

    /// On a wide screen it is a column at the side. The item beside it, which comes after it, can have such rows too.
    private var list: XCUIElement {
        app.collectionViews.containing(NSPredicate(format: "label CONTAINS 'MEM-'")).firstMatch
    }

    private func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    /// A row of an open menu. What stands below its name belongs to its label.
    private func choice(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).onTop
    }

    /// A button that turns something on or off can also be a switch, and a suggestion can be a text.
    private func control(_ label: String) -> XCUIElement { app.descendants(matching: .any)[label].firstMatch }

    private func cell(_ text: String) -> XCUIElement {
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func row(_ text: String, onTop: Bool = false) -> XCUIElement {
        let cells = app.cells.containing(NSPredicate(format: "label CONTAINS %@", text))
        _ = cells.firstMatch.waitForExistence(timeout: 10)
        return onTop ? cells.onTop : cells.firstMatch
    }

    /// A row of the sheet. The same word can stand in the list behind it.
    private func condition(_ name: String) -> XCUIElement {
        let cells = app.cells.containing(NSPredicate(format: "label CONTAINS %@", name))
        _ = button("關閉").waitForExistence(timeout: 10)
        return cells.allElementsBoundByIndex.first { $0.isHittable } ?? cells.firstMatch
    }

    /// A search goes on in the items that are not loaded yet. The last row of the list shows that.
    private func waitForOlderItems() {
        XCTAssertTrue(app.activityIndicators.firstMatch.waitForNonExistence(timeout: 30))
    }

    private func choose(_ first: XCUIElement) {
        first.tap()
        for (count, name) in [(2, "忘記密碼的信要等十分鐘"), (3, "生日禮的通知寄了兩次")] {
            let row = cell(name)
            reach(row)
            row.tap()
            let title = app.navigationBars["已選取\(count)件"]
            // The bar at the bottom can lie on the row and take the tap.
            if !title.waitForExistence(timeout: 5) {
                list.swipeUp(velocity: .slow)
                row.tap()
            }
            XCTAssertTrue(title.waitForExistence(timeout: 5), "\(name) is not chosen")
        }
    }

    /// A row further down does not exist before the list gets there, and an iPhone Duo shows fewer than an iPhone.
    private func reach(_ row: XCUIElement) {
        _ = row.waitForExistence(timeout: 5)
        for _ in 0..<8 where !row.exists || !row.isHittable { list.swipeUp(velocity: .slow) }
        XCTAssertTrue(row.exists && row.isHittable, "The list ends without the row")
    }
}
