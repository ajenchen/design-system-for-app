import SpecRecorderTesting
import XCTest

/// Walks through the flows about one item in Products/TeamWork/. The names of the screens are the names of the
/// nodes there.
@MainActor
final class WorkHandleTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testCreate() throws {
        recorder = try ScreenRecorder.flow("team-work-create", product: "team-work")
        try recorder.shoot("list")
        try recorder.step(from: "list", to: "form", on: button("新增工作")) { $0.startWriting() }
        // Beside the list an item is open, and its title has the same name.
        try recorder.step(from: "form", to: "titled", on: textOnTop("標題")) {
            $0.write("點數頁轉成橫的會空白\n")
        }
        var place: CGFloat = 0
        try recorder.step(from: "titled", to: "kinds", on: inSheet("類型")) {
            place = $0.frame.minY
            $0.tap()
        }
        try recorder.step(from: "kinds", to: "bug", on: inSheet("錯誤")) {
            $0.tap()
            let keyboard = self.app.keyboards.firstMatch
            XCTAssertFalse(keyboard.waitForExistence(timeout: 3), "The keyboard covers what was just chosen")
            XCTAssertEqual(self.inSheet("類型").frame.minY, place, accuracy: 1, "The form stands somewhere else")
        }
        try recorder.change(from: "bug", to: "bug-below") { self.reveal(self.inSheet("標籤"), above: self.sheet) }
        try recorder.step(from: "bug-below", to: "labels", on: inSheet("標籤"))
        try recorder.step(from: "labels", to: "labels-chosen", on: markInSheet("客人回報")) {
            $0.tap()
            self.markInSheet("無障礙").tap()
        }
        try recorder.step(from: "labels-chosen", to: "filled", on: app.back)
        try recorder.step(from: "filled", to: "leaving", on: inBar(["取消", "關閉"]))
        closeQuestion()
        try recorder.change(from: "filled", to: "bug-fields") { self.reveal(self.inSheet("審查者"), above: self.sheet) }
        try recorder.step(from: "bug-fields", to: "created", on: button("新增"))

        try shootSettings(from: "form") { self.button("新增工作").tap() }

        try recorder.restart()
        openForm()
        textOnTop("標題").write("點數頁轉成橫的會空白\n")
        reveal(last(texts("故事點數")), above: sheet)
        textOnTop("故事點數").write("100")
        button("新增").tap()
        XCTAssertFalse(button("新增").waitForNonExistence(timeout: 5), "It takes more points than there can be")

        // The list changes the module of every kind, groups by it and filters for it.
        try recorder.restart()
        openForm()
        textOnTop("標題").write("登入不用再記密碼\n")
        inSheet("類型").tap()
        XCTAssertTrue(app.navigationBars["類型"].waitForExistence(timeout: 10))
        inSheet("專題").tap()
        XCTAssertTrue(app.navigationBars["新增工作"].waitForExistence(timeout: 10), "Nothing was chosen")
        reveal(inSheet("模組"), above: sheet)
        XCTAssertTrue(inSheet("模組").exists, "The largest kind has no module")
        try recorder.finish()
    }

    func testFollow() throws {
        recorder = try ScreenRecorder.flow("team-work-follow", product: "team-work/detail")
        try recorder.shoot("detail")
        try recorder.change(from: "detail", to: "parts") { self.reveal(self.button("新增子任務")) }
        // Before its title it says that it is a sub-item.
        let part = last(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "畫面上說明還要等幾秒")))
        try recorder.step(from: "parts", to: "swiped", on: part, openLeadingActions)
        // The accessibility audit of a screen closes the row again and leaves the list at another place.
        try recorder.restart()
        reveal(button("新增子任務"))
        openLeadingActions(part)
        // The item itself has a button with this name, which comes first.
        try recorder.step(from: "swiped", to: "done", on: last(app.buttons.matching(identifier: "標示為已完成")))
        reveal(button("新增子任務"))
        try recorder.step(from: "done", to: "part-form", on: button("新增子任務"))
        try recorder.step(from: "part-form", to: "part-added", on: button("新增")) {
            // The page behind the form has a field with the same name.
            self.write("請客服寫一則公告\n", at: self.textOnTop("標題"))
            $0.tap()
        }
        let new = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "請客服寫一則公告")).firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 10), "The new sub-item is not there")

        try recorder.restart()
        try recorder.step(from: "detail", to: "history", on: segment("活動"))

        try recorder.restart()
        try recorder.step(from: "detail", to: "menu", on: more)
        try recorder.step(from: "menu", to: "deleting", on: button("刪除"))

        try recorder.restart()
        more.tap()
        try recorder.step(from: "menu", to: "followed", on: button("追蹤")) {
            $0.tap()
            self.reveal(self.last(row: "追蹤的人"))
        }
        expect("追蹤的人", says: "張哲宇")

        try recorder.restart()
        more.tap()
        try recorder.step(from: "menu", to: "parent", on: button("前往上層工作"))

        // Nothing is above this one, so two actions are left, and they stand in the bar without a menu.
        let follow = app.descendants(matching: .any).matching(NSPredicate(format: "label == '追蹤'")).firstMatch
        XCTAssertTrue(follow.waitForExistence(timeout: 10), "Following is not in the bar")
        // The item it was opened from is below it. That is work of its own and stays, without the one above.
        button("刪除").tap()
        XCTAssertTrue(words("留言和照片會一起刪除，底下的工作會留著。").waitForExistence(timeout: 10))
        app.buttons.matching(NSPredicate(format: "label == '刪除'")).onTop.tap()
        XCTAssertTrue(page(of: "驗證碼第二次寄送沒有收到").waitForExistence(timeout: 10), "It took the work below with it")
        reveal(last(row: "上層工作"))
        XCTAssertTrue(last(row: "上層工作").label.contains("未設定"), "It is still a part of what is gone")

        // Whoever opens a sub-item from here has read it.
        try recorder.restart()
        reveal(button("新增子任務"))
        openLeadingActions(part)
        button("標示為未讀").tap()
        let unread = app.buttons.matching(
            NSPredicate(format: "label CONTAINS '未讀' AND label CONTAINS '畫面上說明還要等幾秒'")
        ).firstMatch
        XCTAssertTrue(unread.waitForExistence(timeout: 10))
        part.tap()
        app.back.tap()
        XCTAssertTrue(part.waitForExistence(timeout: 10))
        XCTAssertFalse(unread.exists, "It stays unread")

        // Whoever deletes the item itself is at the list again.
        try recorder.restart()
        let menu = more, other = item("深色模式的圖表看不清楚"), isBeside = other.exists && other.isHittable
        menu.tap()
        button("刪除").tap()
        app.alerts.buttons["刪除"].firstMatch.tap()
        XCTAssertTrue(page(of: "驗證碼第二次寄送沒有收到").waitForNonExistence(timeout: 10), "Its page stays")
        XCTAssertTrue(other.waitForExistence(timeout: 10) && other.isHittable, "The list is not there")
        XCTAssertFalse(item("驗證碼第二次寄送沒有收到").exists, "It is still in the list")
        XCTAssertEqual(app.staticTexts["未選取工作"].exists, isBeside, "Something else lies where it was")

        try recorder.shootSettings(from: "detail")
        try recorder.finish()
    }

    func testFields() throws {
        recorder = try ScreenRecorder.flow("team-work-fields", product: "team-work/detail")
        try recorder.shoot("detail")
        try recorder.step(from: "detail", to: "kinds", on: last(row: "類型"))
        try recorder.step(from: "kinds", to: "kind-asks", on: last(row: "需求"))
        try recorder.step(from: "kind-asks", to: "kind-changed", on: button("更改類型"))
        try recorder.change(from: "kind-changed", to: "story-fields") {
            self.reveal(self.last(row: "更多欄位"))
            self.last(row: "更多欄位").tap()
        }
        try recorder.step(from: "story-fields", to: "link", on: last(row: "設計連結")) { $0.startWriting() }
        try recorder.step(from: "link", to: "link-wrong", on: field) {
            $0.write("設計稿第三版\n")
        }

        try recorder.restart()
        try recorder.step(from: "detail", to: "statuses", on: last(row: "狀態"))
        try recorder.step(from: "statuses", to: "status-changed", on: button("等待確認"))
        expect("狀態", says: "等待確認")

        try fieldsOfEverybody()
        try fieldsOfTheProject()
        try turnOnDue()

        try shootSettings(from: "kinds") {
            // With the largest letters it stands below the screen.
            self.reveal(self.last(row: "類型"))
            self.last(row: "類型").tap()
        }
        try recorder.finish()
    }

    private func fieldsOfEverybody() throws {
        func showGeneral() { reveal(last(row: "上層工作")) }
        try recorder.restart()
        try recorder.change(from: "detail", to: "general", showGeneral)
        try recorder.step(from: "general", to: "people", on: last(row: "負責人"))
        try recorder.step(from: "people", to: "people-chosen", on: mark("藍怡娜"))
        app.back.tap()
        expect("負責人", says: "藍怡娜")

        try recorder.restart()
        showGeneral()
        last(row: "負責人").tap()
        try recorder.step(from: "people", to: "nobody", on: app.searchOnTop) {
            $0.startWriting()
            self.app.typeText("外部廠商")
            let person = self.app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '余品妍'"))
            XCTAssertTrue(person.firstMatch.waitForNonExistence(timeout: 10), "It is the search of the list beside it")
        }

        try recorder.restart()
        showGeneral()
        try recorder.step(from: "general", to: "priorities", on: last(row: "優先順序"))

        try recorder.restart()
        try recorder.change(from: "detail", to: "facts") { self.reveal(self.last(row: "標籤")) }
        let due = last(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "期限")))
        try recorder.step(from: "facts", to: "date", on: due) {
            // The switch at the end clears the date. The rest of the row opens the calendar.
            $0.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        }

        try recorder.restart()
        reveal(last(row: "標籤"))
        try recorder.step(from: "facts", to: "labels", on: last(row: "標籤"))
        mark("iOS").tap()
        app.back.tap()
        expect("標籤", says: "iOS")

        try recorder.restart()
        showGeneral()
        try recorder.step(from: "general", to: "parents-loading", on: last(row: "上層工作"))
        try recorder.change(from: "parents-loading", to: "parents") { self.waitForNetwork() }
    }

    private func fieldsOfTheProject() throws {
        func showMore() {
            reveal(last(row: "更多欄位"))
            last(row: "更多欄位").tap()
        }
        try recorder.restart()
        try recorder.change(from: "detail", to: "more", showMore)
        try recorder.step(from: "more", to: "version", on: last(row: "影響版本")) { $0.startWriting() }
        field.write("2")
        app.back.tap()
        expect("影響版本", says: "7.4.12")

        try recorder.restart()
        showMore()
        try recorder.step(from: "more", to: "modules", on: last(row: "模組")) {
            $0.tap()
            self.waitForNetwork()
        }

        try recorder.restart()
        showMore()
        try recorder.step(from: "more", to: "number", on: last(row: "故事點數"))
        try recorder.step(from: "number", to: "number-saved", on: field) {
            $0.write(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + "8")
            self.app.back.tap()
        }
        expect("故事點數", says: "8點")
    }

    /// The switch fills in a date. It is the today of the app, for the calendar and for the list.
    private func turnOnDue() throws {
        let title = "深色模式的圖表看不清楚"
        try recorder.restart(scene: "team-work/list")
        let row = item(title)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(page(of: title).waitForExistence(timeout: 10))
        reveal(last(row: "標籤"))
        turnOn(last(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "期限"))))
        let month = app.descendants(matching: .any).matching(NSPredicate(format: "value == '2027年3月'")).firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 10), "The calendar opens in another month")
        if !row.exists || !row.isHittable { app.back.tap() }
        let isToday = NSPredicate(
            format: "label CONTAINS %@ AND label CONTAINS '期限今天' AND NOT (label CONTAINS '已逾期')", title
        )
        XCTAssertTrue(app.cells.containing(isToday).firstMatch.waitForExistence(timeout: 10), "The list has another today")
    }

    func testReadOnly() throws {
        recorder = try ScreenRecorder.flow("team-work-read-only", product: "team-work/read-only")
        try recorder.shoot("detail")
        details.tap()
        XCTAssertFalse(app.keyboards.firstMatch.waitForExistence(timeout: 3), "Who may only read can write")
        try recorder.change(from: "detail", to: "general") { self.reveal(self.words("建立時間")) }
        try recorder.step(from: "general", to: "people", on: last(row: "負責人"))

        try recorder.restart()
        try recorder.change(from: "detail", to: "more") {
            self.reveal(self.last(row: "更多欄位"))
            self.last(row: "更多欄位").tap()
        }

        try recorder.restart()
        try recorder.change(from: "detail", to: "facts") { self.reveal(self.last(row: "標籤")) }
        try recorder.step(from: "facts", to: "labels", on: last(row: "標籤"))

        try recorder.restart()
        try recorder.step(from: "detail", to: "comments", on: segment("留言"))

        try recorder.change(from: "detail", to: "forbidden") { try recorder.restart(scene: "team-work/item-forbidden") }
        try recorder.change(from: "detail", to: "missing") { try recorder.restart(scene: "team-work/item-missing") }
        try recorder.change(from: "detail", to: "failed") { try recorder.restart(scene: "team-work/item-failed") }
        // As on the page of the item, so that nothing moves when it comes: offline-shortcuts-gallery of Shortcuts.
        let title = app.navigationBars.staticTexts["MEM-128"].firstMatch
        XCTAssertLessThan(title.frame.height, 30, "The title is large as long as the item is not there")
        try recorder.step(from: "failed", to: "retried", on: retry) {
            $0.tap()
            self.waitForNetwork()
        }
        try recorder.change(from: "detail", to: "no-comments") {
            try recorder.restart(scene: "team-work/item-new")
            segment("留言").tap()
        }
        try recorder.step(from: "no-comments", to: "history", on: segment("活動"))
        try recorder.finish()
    }

    func testPhoto() throws {
        recorder = try ScreenRecorder.flow("team-work-photo", product: "team-work/detail")
        // The iPhone Duo has no app of this name. `record.sh` has put photos into its library.
        if !(ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "").hasPrefix("duo") { PhotoLibrary.fill() }
        try recorder.restart()
        try recorder.shoot("detail")
        // The photos stand below the row that adds one.
        try recorder.change(from: "detail", to: "photos") {
            self.reveal(self.button("加入照片"))
            self.app.window.swipeUp()
        }
        try recorder.step(from: "photos", to: "sources", on: button("加入照片")) {
            $0.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        }
        var photo = app.images.firstMatch
        try recorder.step(from: "sources", to: "library", on: button("選擇照片")) {
            $0.tap()
            photo = PhotoLibrary.choices(in: self.app).firstMatch
        }
        try recorder.step(from: "library", to: "chosen", on: photo)
        try recorder.step(from: "chosen", to: "uploading", on: inBar(["加入", "Add", "完成", "Done"])) {
            $0.tap()
            RunLoop.current.run(until: .now + 2)
            self.app.window.swipeUp()
        }
        try recorder.change(from: "uploading", to: "failed") { self.waitForNetwork() }
        try recorder.step(from: "failed", to: "added", on: retry) {
            $0.tap()
            self.waitForNetwork()
        }

        button("移除新的照片").tap()
        button("還原移除").tap()
        XCTAssertTrue(button("移除新的照片").waitForExistence(timeout: 10), "The photo does not come back")
        segment("活動").tap()
        let added = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "將新的照片加入照片")).firstMatch
        XCTAssertTrue(added.waitForExistence(timeout: 10), "The history does not say who has added the photo")
        try recorder.finish()
    }

    func testDiscuss() throws {
        recorder = try ScreenRecorder.flow("team-work-discuss", product: "team-work/detail")
        try recorder.shoot("detail")
        try recorder.step(from: "detail", to: "comments", on: segment("留言"))
        let composer = field
        try recorder.step(from: "comments", to: "writing", on: composer) {
            $0.write("倒數的畫面我做好了，照片放在詳細資訊裡。")
        }
        try recorder.step(from: "writing", to: "sending", on: button("傳送"))
        try recorder.change(from: "sending", to: "sent") { self.waitForNetwork() }
        try recorder.step(from: "sent", to: "failed", on: composer) {
            $0.write("明天早上可以一起試。")
            self.button("傳送").tap()
            self.waitForNetwork()
        }
        try recorder.step(from: "failed", to: "asks", on: button("尚未送達"))
        try recorder.step(from: "asks", to: "retried", on: retry) {
            $0.tap()
            self.waitForNetwork()
            let comment = self.words("明天早上可以一起試。")
            XCTAssertLessThan(comment.frame.maxY, composer.frame.minY, "The composer lies on what was just sent")
        }

        try recorder.restart()
        segment("留言").tap()
        try recorder.change(from: "comments", to: "long") {
            self.reveal(self.app.descendants(matching: .any)["三支手機的結果"].firstMatch)
        }

        try recorder.restart()
        segment("留言").tap()
        try recorder.step(from: "comments", to: "menu", on: button("張哲宇的留言選項"))
        try recorder.step(from: "menu", to: "editing", on: button("編輯"))
        try recorder.step(from: "editing", to: "edited", on: button("傳送編輯項目")) {
            self.openField.write("下午會好。", at: self.end)
            $0.tap()
        }

        // While somebody writes the list goes up, and the first comment stays under the segments, which take the tap.
        let options = button("魏廷安的留言選項")
        reveal(options)
        options.tap()
        button("回覆").tap()
        openField.write("好，我改。")
        // What is not sent yet stays with the comment that it answers.
        button("關閉").tap()
        XCTAssertTrue(button("傳送回覆").waitForNonExistence(timeout: 5), "The reply does not close")
        XCTAssertFalse(button("傳送").exists, "Everybody would get the words of the reply")
        reveal(options)
        options.tap()
        button("回覆").tap()
        button("傳送回覆").tap()
        // Without the keyboard, and from the first comment on.
        segment("活動").tap()
        segment("留言").tap()
        let reply = words("好，我改。"), next = words("我先把間隔改成60秒")
        XCTAssertTrue(reply.waitForExistence(timeout: 10) && next.waitForExistence(timeout: 10), "The reply is not there")
        XCTAssertLessThan(reply.frame.maxY, next.frame.minY, "It is not below the comment that it answers")

        try recorder.restart()
        segment("留言").tap()
        button("張哲宇的留言選項").tap()
        try recorder.step(from: "menu", to: "deleting", on: button("刪除"))
        try recorder.step(from: "deleting", to: "deleted", on: button("刪除"))

        try shootSettings(from: "comments") { self.segment("留言").tap() }
        try recorder.finish()
    }

    func testFinish() throws {
        recorder = try ScreenRecorder.flow("team-work-finish", product: "team-work/detail")
        try recorder.shoot("detail")
        try recorder.step(from: "detail", to: "finished", on: button("標示為已完成"))

        // The button does not wait until the picture of it has been checked.
        try recorder.restart()
        finish()
        try recorder.step(from: "finished", to: "undone", on: button("還原狀態"))
        reveal(last(row: "狀態"))
        expect("狀態", says: "進行中")

        // A field that is changed in between stays as it is, and the step before it can be taken back all the same.
        try recorder.restart()
        finish()
        reveal(last(row: "優先順序"))
        last(row: "優先順序").tap()
        button("低").tap()
        expect("優先順序", says: "低")
        button("還原狀態").tap()
        expect("優先順序", says: "低")
        // Another page and back again begins at the top.
        segment("活動").tap()
        segment("詳細資訊").tap()
        reveal(last(row: "狀態"))
        expect("狀態", says: "進行中")

        try shootSettings(from: "finished", finish)
        try recorder.finish()
    }

    func testRate() throws {
        recorder = try ScreenRecorder.flow("team-work-rate", product: "team-work/rate")
        try recorder.shoot("detail")
        try recorder.step(from: "detail", to: "rated", on: button("4顆星")) {
            $0.tap()
            // The picture has to show what is tapped next. On an open iPhone Duo it stands below the screen.
            let hidden = self.text("想說的話").frame.maxY - (self.recorder.screen.height - 60)
            guard hidden > 0 else { return }
            let start = $0.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -1))
            let end = start.withOffset(CGVector(dx: 0, dy: -hidden))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        try recorder.step(from: "rated", to: "writing", on: text("想說的話")) {
            self.write("隔天就改好了，謝謝。", at: $0)
        }
        text("想說的話").startWriting(at: end)
        try stopWriting(from: "writing", to: "shown")
        try recorder.finish()
    }

    func testWrite() throws {
        recorder = try ScreenRecorder.flow("team-work-write", product: "team-work/detail")
        let sentence = "改成等一分鐘再寄。"
        try recorder.shoot("detail")
        try recorder.step(from: "detail", to: "writing", on: details) { self.write(sentence, at: $0) }
        details.startWriting(at: end)
        try stopWriting(from: "writing", to: "written")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "The checkmark leaves the keyboard there")
        // On a wide screen the list stays, and another item in it is the way to leave this one.
        let other = item("深色模式的圖表看不清楚")
        try recorder.step(from: "written", to: "list", on: other.exists && other.isHittable ? other : app.back)
        try recorder.change(from: "list", to: "kept") { self.item("驗證碼第二次寄送沒有收到").tap() }
        let kept = details.value as? String ?? ""
        XCTAssertTrue(kept.contains(sentence), "What was written is gone: \(kept)")

        try recorder.restart()
        try recorder.step(from: "detail", to: "naming", on: text("標題")) { self.write("，換號碼才行", at: $0) }
        text("標題").startWriting(at: end)
        try stopWriting(from: "naming", to: "named")
        try recorder.step(from: "named", to: "history", on: segment("活動"))

        try recorder.restart()
        let title = text("標題")
        let before = title.value as? String ?? ""
        write(String(repeating: XCUIKeyboardKey.delete.rawValue, count: before.count + 5), at: title)
        // The list beside it has the title in its rows. Another page and back again is a way to leave it everywhere.
        segment("活動").tap()
        segment("詳細資訊").tap()
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.value as? String, before, "Deleting all of the title leaves a piece of it")

        try shootSettings(from: "writing") { self.write(sentence, at: self.details) }

        // As long as nobody writes, a finger on a link opens it.
        try recorder.restart()
        app.links["簡訊服務的說明"].firstMatch.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 30), "The link does not open")
        safari.terminate()
        try recorder.finish()
    }

    /// Somebody begins to write on the folded phone and opens it. Only the test knows how to fold it again.
    func testFold() throws {
        recorder = try ScreenRecorder.flow("team-work-fold", product: "team-work/detail")
        try recorder.turnHinge(to: 0)
        try recorder.restart()
        try recorder.shoot("detail")
        let height = text("標題").frame.height
        try recorder.step(from: "detail", to: "writing", on: details) { self.write("改成等", at: $0) }
        details.startWriting(at: end)
        try recorder.change(from: "writing", to: "opened") {
            try recorder.turnHinge(to: 180)
            self.expectWritten("改成等")
            print("Opened, the keyboard is there: \(self.app.keyboards.firstMatch.exists)")
        }
        try recorder.step(from: "opened", to: "written", on: details) { self.write("一分鐘再寄。", at: $0) }
        details.startWriting(at: end)
        try recorder.change(from: "written", to: "folded") {
            try recorder.turnHinge(to: 0)
            self.expectWritten("改成等一分鐘再寄。")
            print("Folded, the keyboard is there: \(self.app.keyboards.firstMatch.exists)")
        }
        try recorder.turnHinge(to: 180)
        try recorder.change(from: "written", to: "half") { try recorder.turnHinge(to: 110) }
        try recorder.turnHinge(to: 180)
        try recorder.change(from: "written", to: "upright") { try recorder.turn(isWide: false) }
        try recorder.turnHinge(to: 0)
        try recorder.change(from: "folded", to: "sideways") { try recorder.turn(isWide: true) }
        try recorder.turn(isWide: false)
        try recorder.finish()

        // Whoever goes to another item on the large display stays at that one.
        try recorder.turnHinge(to: 180)
        let other = item("深色模式的圖表看不清楚")
        XCTAssertTrue(other.waitForExistence(timeout: 10), "The list stays away after the phone was upright: \(app.debugDescription)")
        other.tap()
        try recorder.turnHinge(to: 0)
        let title = text("標題")
        XCTAssertTrue(title.waitForExistence(timeout: 10) && title.isHittable, "Folding the phone leaves the item")
        XCTAssertEqual(title.value as? String, "深色模式的圖表看不清楚")
        // Both titles have one line. This one is in sight: of one that has scrolled away XCTest only gives what is left.
        let last = Date.now.addingTimeInterval(10)
        while abs(title.frame.height - height) > 1, Date.now < last { RunLoop.current.run(until: .now + 0.5) }
        XCTAssertEqual(title.frame.height, height, accuracy: 1, "The name has kept the lines of another width")

        try expectFirstStays()
        try expectChoosingGoesOn()
        try expectListWithoutItem()
        try expectTapClosesKeyboard()
    }

    /// What the app itself has opened beside the list stays as well when the phone is folded, as in Contacts and Settings.
    /// Nobody has asked for it, so it is unread until somebody taps its row.
    private func expectFirstStays() throws {
        try recorder.restart(scene: "team-work/list")
        let title = "驗證碼第二次寄送沒有收到", first = page(of: title)
        XCTAssertTrue(item(title).waitForExistence(timeout: 10))
        XCTAssertFalse(first.exists, "A folded phone begins with the list")
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(first.waitForExistence(timeout: 10), "Nothing is open beside the list")
        item(title).press(forDuration: 1)
        button("標示為未讀").tap()
        let unread = app.cells.containing(
            NSPredicate(format: "label CONTAINS '未讀' AND label CONTAINS %@", title)
        ).firstMatch
        XCTAssertTrue(unread.waitForExistence(timeout: 10), "The action did nothing")
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(isReached(first), "Folding the phone leaves what the app has opened: \(app.debugDescription)")
        app.back.tap()
        XCTAssertTrue(isReached(unread), "Folding the phone reads the item, or behind it is no list: \(app.debugDescription)")
        unread.tap()
        XCTAssertTrue(isReached(first), app.debugDescription)
        app.back.tap()
        XCTAssertTrue(isReached(item(title)), app.debugDescription)
        XCTAssertFalse(unread.exists, "It stays unread")
    }

    /// Whoever folds the phone while they choose several stays at the item that is open, as always. Behind it is the list with
    /// what they chose, which they can still change, and both are there when they open the phone.
    private func expectChoosingGoesOn() throws {
        try recorder.turnHinge(to: 180)
        try recorder.restart(scene: "team-work/list")
        let title = "驗證碼第二次寄送沒有收到", other = "深色模式的圖表看不清楚"
        let first = item(title), count = app.navigationBars["已選取1件"].firstMatch
        func choose() {
            button("更多").tap()
            button("選取").tap()
            first.tap()
            XCTAssertTrue(count.waitForExistence(timeout: 5), app.debugDescription)
        }
        func fold(_ when: String, at title: String) throws {
            try recorder.turnHinge(to: 0)
            XCTAssertTrue(isReached(page(of: title)), "\(when), another page is there: \(app.debugDescription)")
        }
        func goBack(_ when: String) {
            app.back.tap()
            XCTAssertTrue(isReached(first), "\(when), there is no list: \(app.debugDescription)")
            XCTAssertTrue(count.exists, "\(when), nothing is chosen any more: \(app.debugDescription)")
            first.tap()
            XCTAssertTrue(count.waitForNonExistence(timeout: 5), "\(when), nobody can take it back: \(app.debugDescription)")
            first.tap()
            XCTAssertTrue(count.waitForExistence(timeout: 5), app.debugDescription)
        }
        func finish(_ when: String) {
            button("完成").tap()
            XCTAssertTrue(count.waitForNonExistence(timeout: 5), app.debugDescription)
            first.tap()
            XCTAssertTrue(isReached(page(of: title)), "\(when), the row opens nothing: \(app.debugDescription)")
        }
        XCTAssertTrue(page(of: title).waitForExistence(timeout: 10), "Nothing is open beside the list")
        item(other).tap()
        XCTAssertTrue(page(of: other).waitForExistence(timeout: 10), app.debugDescription)
        choose()
        try fold("Folded", at: other)
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(page(of: other).waitForExistence(timeout: 10), "Another item is open than before: \(app.debugDescription)")
        XCTAssertTrue(count.exists, "Opened again, nothing is chosen any more: \(app.debugDescription)")
        try fold("Folded again", at: other)
        goBack("Folded again")
        finish("Folded again")

        // Begun on the small display, where nothing is open. Beside the list the app opens the first item.
        app.back.tap()
        XCTAssertTrue(isReached(first), app.debugDescription)
        choose()
        try recorder.turnHinge(to: 180)
        try fold("Begun on the small display", at: title)
        goBack("Begun on the small display")
        finish("Begun on the small display")
    }

    /// Whoever taps an item on the large display and deletes it there has the list on the small one, and no page of what is gone.
    private func expectListWithoutItem() throws {
        try recorder.turnHinge(to: 180)
        try recorder.restart(scene: "team-work/list")
        let title = "深色模式的圖表看不清楚", row = item("驗證碼第二次寄送沒有收到")
        XCTAssertTrue(item(title).waitForExistence(timeout: 10), app.debugDescription)
        item(title).tap()
        XCTAssertTrue(page(of: title).waitForExistence(timeout: 10), app.debugDescription)
        button("刪除").tap()
        XCTAssertTrue(words("子任務、留言和照片會一起刪除。").waitForExistence(timeout: 10), app.debugDescription)
        app.buttons.matching(NSPredicate(format: "label == '刪除'")).onTop.tap()
        XCTAssertTrue(app.staticTexts["未選取工作"].waitForExistence(timeout: 10), "An item is open, so this proves nothing")
        try recorder.turnHinge(to: 0)
        XCTAssertFalse(words("找不到這件工作").waitForExistence(timeout: 3), "The deleted item is back: \(app.debugDescription)")
        XCTAssertTrue(isReached(row), "An empty page lies on the list: \(app.debugDescription)")
    }

    /// What opens by itself beside the list takes the keyboard from nobody who is searching. iOS leaves it there when the phone is
    /// opened. Whoever then taps the row wants to see the item, also when that is open already.
    private func expectTapClosesKeyboard() throws {
        let keyboard = app.keyboards.firstMatch, title = "深色模式的圖表看不清楚"
        try recorder.restart(scene: "team-work/list")
        app.search.startWriting()
        app.searchFields.firstMatch.typeText("深色")
        XCTAssertTrue(keyboard.exists, app.debugDescription)
        try recorder.turnHinge(to: 180)
        XCTAssertTrue(page(of: title).waitForExistence(timeout: 10), "What was found is not open: \(app.debugDescription)")
        RunLoop.current.run(until: .now + 3)
        XCTAssertTrue(keyboard.exists, "What opens by itself takes the keyboard away")
        item(title).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "The keyboard covers the item that somebody asked for")
    }

    /// Whether a finger gets there, once the page stands still.
    private func isReached(_ element: XCUIElement) -> Bool {
        let isThere = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: element)
        return XCTWaiter().wait(for: [isThere], timeout: 10) == .completed
    }

    private func expectWritten(_ words: String) {
        XCTAssertTrue(details.waitForExistence(timeout: 10) && details.isHittable, "The item is not there")
        let text = details.value as? String ?? ""
        XCTAssertTrue(text.contains(words), "What was written is gone: \(text)")
    }

    // MARK: Finding things

    private func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    /// On a wide screen the list next to the item has a bar of its own, which comes first.
    private func inBar(_ labels: [String]) -> XCUIElement {
        let named = NSPredicate(format: "label IN %@", labels)
        let buttons = app.navigationBars.buttons.matching(named)
        // A folded iPhone Duo has its buttons in a column at the side.
        guard buttons.firstMatch.waitForExistence(timeout: 5) else { return last(app.buttons.matching(named)) }
        return last(buttons)
    }

    /// The menu of the item. The list beside it has one with the same name, and on an open iPhone Duo only that one is in
    /// a navigation bar: the buttons of the item stand in a column at its right.
    private var more: XCUIElement {
        let all = app.buttons.matching(NSPredicate(format: "label == '更多'"))
        _ = all.firstMatch.waitForExistence(timeout: 10)
        let reached = all.allElementsBoundByIndex.filter { $0.isHittable }
        return reached.max { $0.frame.midX < $1.frame.midX } ?? all.firstMatch
    }

    /// With 「格式」 above its keyboard a folded iPhone Duo has room for two buttons, and iOS puts the checkmark into 「更多」.
    private func stopWriting(from: String, to: String) throws {
        let more = app.buttons["更多"].firstMatch, done = app.buttons.matching(NSPredicate(format: "label == '完成'"))
        let isInMenu = !done.firstMatch.waitForExistence(timeout: 5) && more.isHittable
        try recorder.step(from: from, to: to, on: isInMenu ? more : inBar(["完成"])) {
            $0.tap()
            if isInMenu { done.onTop.tap() }
        }
    }

    /// The first place to write something. A field for several lines is a text view.
    private var field: XCUIElement { fields.firstMatch }

    /// The first one that is not turned off. While somebody changes a comment, the field below the comments is.
    private var openField: XCUIElement { fields.allElementsBoundByIndex.first { $0.isEnabled } ?? field }

    private var fields: XCUIElementQuery {
        app.descendants(matching: .any)
            .matching(NSPredicate(
                format: "elementType == %d OR elementType == %d",
                XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue
            ))
    }

    /// A place to write, by its name.
    private func text(_ name: String) -> XCUIElement { texts(name).firstMatch }

    /// The same on the sheet or page that was opened last. On iPad the page behind a sheet comes and goes in the order of
    /// things while somebody writes, so this holds on to the field itself and not to its number.
    private func textOnTop(_ name: String) -> XCUIElement {
        let named = texts(name)
        _ = named.firstMatch.waitForExistence(timeout: 10)
        return named.allElementsBoundByAccessibilityElement.last { $0.isHittable } ?? last(named)
    }

    private func texts(_ name: String) -> XCUIElementQuery {
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND elementType IN %@", name, types))
    }

    /// The description of the item, whether people can change it or not.
    private var details: XCUIElement {
        app.textViews.matching(NSPredicate(format: "value BEGINSWITH %@", "第一次的簡訊有收到")).firstMatch
    }

    private var retry: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "再試一次")).firstMatch
    }

    private func segment(_ label: String) -> XCUIElement { app.segment(label) }

    /// An item in the list. Before its title it can say that it is unread or important.
    private func item(_ title: String) -> XCUIElement {
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    /// The title on the page of an item that people can change.
    private func page(of title: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == '標題' AND value == %@", title)).firstMatch
    }

    private func words(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    /// The list of all items, next to this one on a wide screen, has the same words. It comes first.
    private func last(row title: String) -> XCUIElement { last(rows(title)) }

    private func last(_ query: XCUIElementQuery) -> XCUIElement {
        _ = query.firstMatch.waitForExistence(timeout: 10)
        return query.allElementsBoundByIndex.last ?? query.element(boundBy: 0)
    }

    /// The list of the sheet. What it covers has rows with the same names, and comes after it. Not the one of the app: above
    /// the keyboard, which is a window of its own, iOS has a list of words.
    private var sheet: XCUIElement { app.window.collectionViews.element(boundBy: 0) }

    /// A row of the sheet, or of the page that was opened in it.
    private func inSheet(_ title: String) -> XCUIElement {
        let row = sheet.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).element(boundBy: 0)
        _ = row.waitForExistence(timeout: 3)
        return row
    }

    /// Where several can be chosen, as in `mark`.
    private func markInSheet(_ title: String) -> XCUIElement {
        let row = sheet.cells.containing(NSPredicate(format: "label BEGINSWITH %@", title)).element(boundBy: 0)
        _ = row.waitForExistence(timeout: 3)
        return row
    }

    /// Where several can be chosen, a row is no button: iOS marks its cell.
    private func mark(_ title: String) -> XCUIElement {
        last(app.cells.containing(NSPredicate(format: "label BEGINSWITH %@", title)))
    }

    private func rows(_ title: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title))
    }

    /// A row of the item has the value that was chosen for it.
    private func expect(_ title: String, says value: String) {
        let row = rows(title).matching(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "\(title) does not say \(value)")
    }

    // MARK: Doing things

    /// The title of the item beside the list stays in reach until the form lies on it.
    private func openForm() {
        button("新增工作").tap()
        XCTAssertTrue(app.navigationBars["新增工作"].waitForExistence(timeout: 10))
        RunLoop.current.run(until: .now + 1)
    }

    private func finish() {
        reveal(button("標示為已完成"))
        button("標示為已完成").tap()
    }

    /// A screen further on in the flow, dark and with the largest text. `steps` lead to it from the first one.
    private func shootSettings(from screen: String, _ steps: () -> Void) throws {
        try recorder.change(from: screen, to: "dark") {
            try recorder.restart(.dark)
            steps()
        }
        try recorder.change(from: "dark", to: "largest") {
            try recorder.restart(.largest)
            steps()
        }
    }

    /// A switch that did not hear the first tap gets one more, and the log says so, with what was on the screen.
    private func turnOn(_ toggle: XCUIElement) {
        for tap in 1...2 {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.5)).tap()
            let isOn = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: toggle)
            if XCTWaiter().wait(for: [isOn], timeout: 5) == .completed { return }
            print("The switch has not heard tap \(tap):\n\(app.debugDescription)")
        }
        XCTFail("The switch is still off after two taps")
    }

    /// Goes on with a text that is there: a tap at the end of its last line, and then the words.
    private func write(_ words: String, at element: XCUIElement) {
        reveal(element)
        element.write(words, at: end)
    }

    private let end = CGVector(dx: 0.97, dy: 0.97)

    /// Only as far as the actions are wide: a swipe over the whole row can also be the one that goes back. On a slow
    /// Mac the app can take the swipe for a tap, and opens the item. Then the way begins again.
    private func openLeadingActions(_ row: XCUIElement) {
        for _ in 1...3 {
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            let end = start.withOffset(CGVector(dx: 150, dy: 0))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
            if button("標示為未讀").waitForExistence(timeout: 5) { return }
            XCTAssertNoThrow(try recorder.restart())
            reveal(button("新增子任務"))
        }
        XCTFail("The row does not show what a swipe opens")
    }

    /// The pretended network of the example takes eight seconds while it is recorded.
    private func waitForNetwork() { RunLoop.current.run(until: .now + 9) }

    /// A tap beside the question means no.
    private func closeQuestion() {
        app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
    }

    /// Scrolls the item, which is the column at the end on a wide screen, until something is well above the bottom and
    /// not under the segments. In a sheet it is the list of the sheet, which can end far above the bottom of the screen.
    private func reveal(_ element: XCUIElement, above sheet: XCUIElement? = nil) {
        let window = app.window
        let limit = min(window.frame.height * 0.8, (sheet?.frame.maxY ?? .infinity) - 60)
        let segments = segment("詳細資訊")
        for _ in 0..<24 {
            // They come down again with the title of the page.
            let top = segments.exists ? segments.frame.maxY : 0
            // A row far below does not exist yet.
            var way: CGFloat = -0.3
            if element.exists {
                let frame = element.frame
                if frame.maxY > limit {
                    // No further than it has to go, or the rows above it end up under the segments.
                    way = max(-0.3, (limit - frame.maxY) / window.frame.height - 0.03)
                } else if frame.minY < top, frame.height < (limit - top) * 0.9 {
                    way = min(0.3, (top - frame.minY) / window.frame.height + 0.03)
                } else {
                    return
                }
            }
            scroll(from: way < 0 ? 0.65 : 0.35, by: way)
        }
    }

    /// Both are parts of the height of the screen.
    private func scroll(from: CGFloat, by way: CGFloat) {
        let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: from))
        let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: from + way))
        // Without the speed that would carry it on.
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
    }
}
