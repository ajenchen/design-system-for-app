import SpecRecorderTesting
import XCTest

/// The field for a comment: it grows with what somebody writes, as far as the title, as in Messages
/// (`ConversationTests`). Answering and editing open the keyboard. What was not delivered asks when its mark is tapped.
@MainActor
final class CommentTests: XCTestCase {
    private func open(_ example: String, of component: String = "Comment") throws -> XCUIApplication {
        try record(example, of: component).app
    }

    private func record(
        _ example: String, of component: String = "Comment", as kind: String = "measured"
    ) throws -> ScreenRecorder {
        continueAfterFailure = false
        let name = "\(component.lowercased())-\(example)"
        try skipUnlessWanted(component == "Comment" ? "comment-answering" : name, in: component)
        return try ScreenRecorder("\(name)-\(kind)", scene: "\(component)/\(example)")
    }

    private func field(_ app: XCUIApplication) -> XCUIElement {
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        return app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN %@", types)).firstMatch
    }

    func testAnsweringOpensTheKeyboard() throws {
        let app = try open("answering")
        // What is behind the thread is still in the tree of a test, but no finger reaches it.
        let other = app.staticTexts["鑰匙在東館櫃台，找值班的人拿。"].firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        XCTAssertTrue(becomesTrue(every: 0.25) { other.isHittable }, "Before that it is reached")
        app.buttons["林以澄的留言選項"].firstMatch.tap()
        app.buttons["回覆"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), "「回覆」 opens the keyboard")
        XCTAssertTrue(becomesTrue(every: 0.25) { !other.isHittable }, "Only the thread is left")
        // Beside the comments, between the last one and the field.
        let thread = app.staticTexts["帶延長線，兩條。"].firstMatch.frame, field = field(app).frame
        app.window.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.window.frame.midX, dy: (thread.maxY + field.minY) / 2 + 20)).tap()
        XCTAssertTrue(becomesTrue(every: 0.25) { other.isHittable }, "A tap goes back")
    }

    /// The blurred page goes on beside the round corners of the keyboard. In the dark an edge would be seen there.
    func testBlurGoesBehindTheKeyboard() throws {
        let recorder = try record("answering", as: "blur"), app = recorder.app
        try recorder.restart(.dark)
        let menu = app.buttons["林以澄的留言選項"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), app.debugDescription)
        menu.tap()
        app.buttons["回覆"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), "「回覆」 opens the keyboard")
        pause(2)
        let edge = CGRect(x: 0, y: field(app).frame.maxY, width: 1, height: 34)
        XCTAssertLessThan(try Picture(recorder).contrast(in: edge), 1.1, "Nothing ends where the keyboard begins")
    }

    /// With the largest text the thread has no room as a whole, and the newest reply is what stands above the field.
    func testNewestReplyStandsAboveTheField() throws {
        let recorder = try record("answering", as: "newest"), app = recorder.app
        try recorder.restart(.largest)
        let menu = app.buttons["林以澄的留言選項"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), app.debugDescription)
        menu.tap()
        app.buttons["回覆"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), "「回覆」 opens the keyboard")
        pause(2)
        // The page behind has the same words.
        let replies = app.staticTexts.matching(identifier: "帶延長線，兩條。").allElementsBoundByIndex.map(\.frame)
        let top = app.navigationBars.firstMatch.frame.maxY, end = field(app).frame.minY
        print("NEWEST REPLY \(replies), from \(top) to \(end)")
        XCTAssertTrue(replies.contains { $0.maxY > top && $0.maxY <= end }, "The newest reply is behind the field")
        // The glass begins 9.5 above the words in it, and iOS keeps 16 free above that: `.safeAreaPadding(.bottom)`.
        let cards = app.cells.containing(.staticText, identifier: "帶延長線，兩條。").allElementsBoundByIndex.map(\.frame)
        let free = cards.map { end - 9.5 - $0.maxY }
        print("ABOVE THE FIELD \(free)")
        XCTAssertTrue(free.contains { abs($0 - 16) < 8 }, "The card touches the field: \(free)")
        try recorder.shoot("newest")
        try recorder.finish()
    }

    /// What was just sent stands above the field, whatever becomes of it. On an iPhone Duo the title of the page comes back
    /// when 「傳送中」 is gone, and pushes the list down.
    func testSentCommentStaysAboveTheField() throws {
        continueAfterFailure = false
        let name = "comment-sending"
        try skipUnlessWanted(name, in: "Comment", devices: ["duo", "duo-folded"])
        let app = try ScreenRecorder("\(name)-measured", scene: "Comment/sending").app
        let composer = field(app), sending = app.staticTexts["傳送中"].firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 10), app.debugDescription)

        func send(_ words: String) {
            composer.write(words)
            // The button comes with the first letter.
            pause(1)
            let button = app.buttons["傳送"].firstMatch, place = button.frame
            button.tap()
            let isThere = app.staticTexts[words].firstMatch.waitForExistence(timeout: 10)
            let after = "the button was at \(place) and is at \(button.frame), the field says \(composer.value ?? "")"
            XCTAssertTrue(isThere, "Nothing was sent: \(after)\n\(app.debugDescription)")
        }
        func isSeen(_ words: String, _ when: String) {
            // Longer than the title needs to come back, and the list to go there again.
            pause(3)
            let comment = app.staticTexts[words].firstMatch.frame, field = composer.frame
            print("SENT COMMENT \(when): \(comment), the field \(field)")
            XCTAssertGreaterThan(comment.height, 0, "\(when): it is not there")
            XCTAssertLessThan(comment.maxY, field.minY, "\(when): the field lies on what was just sent")
        }

        send("我帶延長線。")
        // It may be gone before a test asks for it.
        XCTAssertTrue(sending.waitForNonExistence(timeout: 10))
        isSeen("我帶延長線。", "delivered")
        send("投影機也麻煩你們。")
        let mark = app.buttons["尚未送達"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 10), app.debugDescription)
        isSeen("投影機也麻煩你們。", "not delivered")
        mark.tap()
        app.buttons["再試一次"].firstMatch.tap()
        XCTAssertTrue(mark.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(sending.waitForNonExistence(timeout: 10))
        isSeen("投影機也麻煩你們。", "delivered when it was sent again")
    }

    /// The first touch sends, wherever in 44 by 44 points the finger comes down. Beside the capsule that people see, the
    /// field took it once, and nothing was sent.
    func testFirstTouchSends() throws {
        continueAfterFailure = false
        let name = "comment-sending"
        try skipUnlessWanted(name, in: "Comment", devices: ["duo", "duo-folded"])
        let app = try ScreenRecorder("\(name)-touched", scene: "Comment/sending").app
        let composer = field(app)
        XCTAssertTrue(composer.waitForExistence(timeout: 10), app.debugDescription)
        // From the middle of its place for a finger, as far as one point from the edge. The capsule is 38 by 28.
        let touches: [(words: String, x: CGFloat, y: CGFloat)] = [
            ("我帶延長線。", 0, 0), ("還有補光燈。", -16, -14), ("梯子也帶。", 0, -21),
            ("麥克風呢？", 0, 21), ("我七點到。", -21, 0), ("待會見。", 21, 0),
        ]
        var missed: [String] = []
        for (words, x, y) in touches {
            composer.write(words)
            pause(1)
            let button = app.buttons["傳送"].firstMatch, place = button.frame
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: x, dy: y)).tap()
            let isSent = app.staticTexts[words].firstMatch.waitForExistence(timeout: 5)
            print("FIRST TOUCH \(x), \(y) from the middle of \(place): \(isSent ? "sent" : "nothing was sent")")
            if isSent { continue }
            missed.append("\(x), \(y)")
            button.tap()
        }
        XCTAssertEqual(missed, [], "Nothing was sent")
    }

    /// What is written on the page comes into it: a changed comment, and a reply below the others.
    func testAnswerAndChangeStayOnThePage() throws {
        // A simulator whose keyboard opens for the first time drops what is typed into it, until the app starts again. That
        // the first words arrive is checked in `testChangingACommentOpensTheKeyboard`.
        var app = try openChanging()
        if !isChanged(app) {
            print("KEYS LOST \(app.keyboards.firstMatch.exists)")
            app = try openChanging()
        }
        XCTAssertTrue(isChanged(app), app.debugDescription)
        app.buttons["傳送編輯項目"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["帶延長線，兩條。還有燈。"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["林以澄的留言選項"].firstMatch.tap()
        app.buttons["回覆"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        app.typeText("好")
        app.buttons["傳送回覆"].firstMatch.tap()
        let reply = app.staticTexts["好"].firstMatch, next = app.staticTexts["鑰匙在東館櫃台，找值班的人拿。"].firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertLessThan(reply.frame.maxY, next.frame.minY, "Below the comment that was answered")
    }

    /// A reply that was begun is not sent to everybody, and a new comment that was begun is no reply. Each waits where
    /// it was written.
    func testNewCommentAndReplyKeepTheirWords() throws {
        let app = try open("answering"), menu = app.buttons["林以澄的留言選項"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), app.debugDescription)
        func has(_ words: String) -> Bool { becomesTrue { field(app).value as? String == words } }
        func answer() {
            menu.tap()
            app.buttons["回覆"].firstMatch.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
            pause(1)
        }
        field(app).write("我也會帶")
        XCTAssertTrue(has("我也會帶"), "A simulator that drops what is typed proves nothing")
        answer()
        XCTAssertFalse(field(app).value as? String == "我也會帶", "What everybody would get is no reply")
        app.typeText("我六點到")
        XCTAssertTrue(has("我六點到"), "\(field(app).value ?? "nothing")")
        // The photo in the field: a comment that was sent has no ×.
        let photo = app.buttons["移除樓梯"].firstMatch
        app.buttons["加入照片"].firstMatch.tap()
        XCTAssertTrue(photo.waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["關閉"].firstMatch.tap()
        XCTAssertTrue(has("我也會帶"), "The new comment is still there, not the reply: \(field(app).value ?? "nothing")")
        XCTAssertTrue(photo.waitForNonExistence(timeout: 5), "Everybody would get the photo of the reply")
        answer()
        XCTAssertTrue(has("我六點到"), "The reply is still there: \(field(app).value ?? "nothing")")
        XCTAssertTrue(photo.exists, "Its photo is not")
        app.buttons["傳送回覆"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["我六點到"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(has("我也會帶"), "Only the reply was sent: \(field(app).value ?? "nothing")")
        XCTAssertTrue(photo.waitForNonExistence(timeout: 5), "Its photo was not sent with it")
    }

    /// Somebody changes a comment and has written more words.
    private func openChanging() throws -> XCUIApplication {
        let app = try open("answering")
        let menu = app.buttons["許家禾的留言選項"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), app.debugDescription)
        menu.tap()
        app.buttons["編輯"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        app.typeText("還有燈。")
        return app
    }

    private func isChanged(_ app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "value == '帶延長線，兩條。還有燈。'")).firstMatch
            .waitForExistence(timeout: 5)
    }

    /// The page writes down what VoiceOver reaches on it.
    func testOnlyTheThreadIsSpoken() throws {
        let spoken = try open("spoken").staticTexts["spoken"].firstMatch
        XCTAssertTrue(spoken.waitForExistence(timeout: 20))
        for text in ["每一列都在", "前面的留言"] { XCTAssertTrue(spoken.label.contains(text), spoken.label) }
        for text in ["頁面上別的字", "後面的留言"] { XCTAssertFalse(spoken.label.contains(text), spoken.label) }
    }

    func testChangingACommentOpensTheKeyboard() throws {
        let app = try open("answering")
        app.buttons["許家禾的留言選項"].firstMatch.tap()
        app.buttons["編輯"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), "「編輯」 opens the keyboard")
        app.typeText("還有燈。")
        // The field for a new comment is still below, dimmed.
        let comment = app.descendants(matching: .any).matching(NSPredicate(format: "value == '帶延長線，兩條。還有燈。'"))
            .firstMatch
        XCTAssertTrue(comment.waitForExistence(timeout: 5), "The comment is the field")
        XCTAssertGreaterThan(comment.frame.height, 15, "A field without a size of its own is nothing empty in a row")
        let words = comment.frame, cancel = app.buttons["取消編輯"].firstMatch, send = app.buttons["傳送編輯項目"].firstMatch
        print("EDITED COMMENT × \(cancel.frame), words \(words), ✓ \(send.frame)")
        // 12 to the glass, and 16 from there to the words.
        XCTAssertEqual(words.minX - cancel.frame.maxX, 28, accuracy: 1, "× before the words, as in Messages")
        let edge = app.window.frame.width - send.frame.maxX
        XCTAssertEqual(cancel.frame.midX, edge + 45 / 2, accuracy: 1, "× below the portraits, ✓ at the edge of the row")
        XCTAssertEqual(send.frame.minX - words.maxX, 28, accuracy: 1, "✓ behind them")
        XCTAssertEqual(cancel.frame.midY, words.midY, accuracy: 1, "In the middle of the field")
        XCTAssertEqual(cancel.frame.width, 38, accuracy: 0.7)
        cancel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 21)).tap()
        XCTAssertTrue(app.buttons["許家禾的留言選項"].waitForExistence(timeout: 5), "Room for a finger, 44 high")
    }

    /// As in Messages: the field for a new comment waits below, and what was begun there is still in it afterwards.
    func testNewCommentWaitsWhileAnotherIsChanged() throws {
        let recorder = try record("answering", as: "waiting"), app = recorder.app
        let begun = field(app)
        XCTAssertTrue(begun.waitForExistence(timeout: 10))
        begun.write("我也會帶")
        let change = {
            app.buttons["許家禾的留言選項"].firstMatch.tap()
            app.buttons["編輯"].firstMatch.tap()
        }
        change()
        let cancel = app.buttons["取消編輯"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        let below = app.descendants(matching: .any).matching(NSPredicate(format: "value == '我也會帶'")).firstMatch
        XCTAssertTrue(below.exists, "It stays where it is")
        XCTAssertFalse(below.isEnabled, "Nobody writes there meanwhile")
        cancel.tap()
        XCTAssertTrue(app.buttons["許家禾的留言選項"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(below.value as? String, "我也會帶", "What was begun is still there")
        XCTAssertTrue(below.isEnabled)
        change()
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        // Last, because nothing can be tapped after it: `AppDriver.isBusyForGood`.
        try recorder.shoot("waiting")
        try recorder.finish()
    }

    func testEditedShowsWhatWasThereBefore() throws {
        let app = try open("versions")
        let before = app.staticTexts["改成星期三下午兩點集合。"].firstMatch
        XCTAssertFalse(before.exists)
        app.buttons["已編輯"].firstMatch.tap()
        XCTAssertTrue(before.waitForExistence(timeout: 5), "As in Messages")
        XCTAssertLessThan(before.frame.maxY, app.staticTexts["改成星期四下午兩點集合。"].firstMatch.frame.minY)
        app.buttons["隱藏編輯"].firstMatch.tap()
        XCTAssertTrue(before.waitForNonExistence(timeout: 5))
    }

    func testMarkAsksToTryAgain() throws {
        let app = try open("states")
        let mark = app.buttons["尚未送達"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 10))
        let (words, state) = (app.staticTexts["改成星期四下午兩點集合。"].firstMatch.frame, app.staticTexts["已編輯"].firstMatch.frame)
        XCTAssertGreaterThanOrEqual(state.minY, words.maxY, "Below the words, as in Messages")
        XCTAssertEqual(state.minX, words.minX, accuracy: 0.5)
        mark.tap()
        XCTAssertTrue(app.buttons["再試一次"].waitForExistence(timeout: 5), "The mark asks")
        XCTAssertTrue(app.buttons["拷貝"].exists, "and has what the menu of a comment has")
    }

    /// 「刪除」 asks at the comment, in its menu and at the mark of what was not delivered.
    func testDeletingAsks() throws {
        for (example, menu, words) in [
            ("menu", "許家禾的留言選項", "投影機的線我放回活動中心了。"), ("states", "尚未送達", "那我負責開門。"),
            ("answering", "許家禾的留言選項", "帶延長線，兩條。"),
        ] {
            let app = try open(example)
            let comment = app.staticTexts[words].firstMatch, delete = app.buttons["刪除留言"].firstMatch
            let ask = {
                app.buttons[menu].firstMatch.tap()
                app.buttons["刪除"].firstMatch.tap()
                XCTAssertTrue(delete.waitForExistence(timeout: 5), "\(example): it asks")
            }
            XCTAssertTrue(comment.waitForExistence(timeout: 10))
            let title = app.staticTexts["尚未送達"].firstMatch
            XCTAssertEqual(title.exists, example == "states", "\(example): the title of a group")
            ask()
            app.closeQuestion(about: "刪除留言")
            XCTAssertFalse(delete.exists, "\(example): the question is gone")
            XCTAssertTrue(comment.exists, "\(example): without an answer it stays")
            ask()
            delete.tap()
            XCTAssertTrue(comment.waitForNonExistence(timeout: 5), "\(example): it is gone")
            XCTAssertTrue(title.waitForNonExistence(timeout: 5), "\(example): the title of its group is still there")
            let first = app.staticTexts["星期五我先去開門，還需要帶什麼嗎？"].firstMatch
            XCTAssertEqual(first.exists, example == "answering", "\(example): only the reply goes")
        }
    }

    /// A photo has room for two fingers, one opens it and one takes it away, and the × leaves the next photo alone.
    func testPhotoHasRoomForTwoButtons() throws {
        let app = try open("photos", of: "Attachment")
        let photo = app.buttons["木工坊的桌子"].firstMatch, remove = app.buttons["移除木工坊的桌子"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(min(remove.frame.width, remove.frame.height), 43.9)
        XCTAssertGreaterThanOrEqual(min(remove.frame.minX - photo.frame.minX, photo.frame.height), 43.9)
        let next = app.buttons["剛鋸好的木板"].firstMatch
        XCTAssertLessThanOrEqual(remove.frame.maxX, next.frame.minX)
        remove.tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 5), "A tap on the × takes the photo away")
        next.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.75)).tap()
        let preview = app.otherElements["QLPreviewControllerView"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "A tap on the photo opens it")
        let square = try open("photos").buttons["屋頂的門"].firstMatch
        XCTAssertTrue(square.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(min(square.frame.width, square.frame.height), 88)
    }

    /// Back in a draft, a tap behind its words goes on writing there, as in a field of iOS.
    func testTapBehindTheWordsWritesThere() throws {
        func text(of field: XCUIElement, in app: XCUIApplication) -> String? {
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)).tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
            app.typeText("好")
            return field.value as? String
        }
        let ours = try open("typing")
        let written = text(of: field(ours), in: ours)
        let ios = try ScreenRecorder("comment-field-of-ios-measured", scene: "NavigationBar/edit-as-a-whole").app
        ios.buttons["編輯"].firstMatch.tap()
        let note = ios.descendants(matching: .any).matching(NSPredicate(format: "value BEGINSWITH '會用到'")).firstMatch
        XCTAssertEqual(text(of: note, in: ios), "會用到投影機和延長線。好", "A field of iOS")
        XCTAssertEqual(written, "明天好", "Ours")
    }

    /// Without avatars a reply begins where the comment above it does.
    func testLargestTextHasTheWholeWidth() throws {
        let name = "comment-thread"
        try skipUnlessWanted(name, in: "Comment")
        let recorder = try ScreenRecorder("\(name)-measured", scene: "Comment/thread")
        try recorder.restart(.largest)
        let names = ["林以澄", "許家禾"].map {
            recorder.app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "\($0)，")).firstMatch
        }
        for name in names { XCTAssertTrue(name.waitForExistence(timeout: 10)) }
        XCTAssertEqual(names[0].frame.minX, names[1].frame.minX, accuracy: 0.7)
    }

    /// Whoever changes a comment can always reach the button to send it, also when the words fill the page.
    func testCheckmarkIsNotCoveredAtTheLargestText() throws {
        let name = "comment-editing"
        try skipUnlessWanted(name, in: "Comment")
        let recorder = try ScreenRecorder("\(name)-measured", scene: "Comment/editing")
        try recorder.restart(.largest)
        let app = recorder.app
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        app.typeText("還有燈和工具箱。")
        let send = app.buttons["傳送編輯項目"].firstMatch, plus = app.buttons["加入照片"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        pause(1)
        print("CHECKMARK \(send.frame), plus \(plus.frame)")
        XCTAssertLessThanOrEqual(send.frame.maxY, plus.frame.minY, "Above the field for a new comment")
        XCTAssertTrue(send.isHittable)
    }

    /// Between the title and the field for a new comment there is room for one line. Somebody may turn the phone while
    /// the keyboard still opens, sooner or later, and when it is open.
    func testChangedCommentIsNotCoveredWhenThePhoneTurns() throws {
        let recorder = try record("editing", as: "turned"), app = recorder.app
        let send = app.buttons["傳送編輯項目"].firstMatch, plus = app.buttons["加入照片"].firstMatch
        var covered: [String] = []
        for wait in [0, 0.3, 0.6, 1, 1.5, 4] {
            app.putUpright()
            app.terminate()
            try recorder.restart()
            pause(wait)
            layOnItsSide(app)
            pause(4)
            let title = app.navigationBars.firstMatch.frame
            let places = "after \(wait) s ✓ \(send.frame), title \(title), plus \(plus.frame)"
            print("TURNED \(places)")
            // The circle of the plus is 40 high, its frame 44, for a finger.
            let isSeen = send.frame.minY >= title.maxY - 1 && send.frame.maxY <= plus.frame.midY - 20 + 0.5
            if !isSeen { covered.append(places) }
        }
        try recorder.shoot("turned")
        try recorder.finish()
        // Otherwise XCTest waits a minute each time the phone is turned back, because of the picture with a keyboard.
        try recorder.restart()
        XCTAssertEqual(covered, [])
    }

    /// Photos and words scroll as one, as in Messages: the line somebody writes and the button to send it are never
    /// behind the keyboard, also when there is no room for the photos.
    func testLineBelowPhotosIsNotCoveredWhenThePhoneTurns() throws {
        let name = "comment-composer"
        try skipUnlessWanted(name, in: "Comment")
        let recorder = try ScreenRecorder("\(name)-test", scene: "Comment/composer")
        let app = recorder.app
        let photo = app.images["壞掉的燈"].firstMatch, send = app.buttons["傳送"].firstMatch, words = field(app)
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        words.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        app.typeText("好")
        try recorder.shoot("written")
        // A `defer` does not run when an assertion ends the test, and all pictures after it would be on their side.
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(3)
        try recorder.shoot("turned")
        app.typeText("了")
        try recorder.shoot("turned-written")
        try recorder.finish()
        let title = app.navigationBars.firstMatch.frame, keyboard = app.keyboardTop
        print("PHOTOS TURNED \(photo.frame), words \(words.frame), ↑ \(send.frame), title \(title), keyboard \(keyboard)")
        XCTAssertLessThanOrEqual(words.frame.maxY, keyboard)
        XCTAssertLessThanOrEqual(send.frame.maxY, keyboard)
        XCTAssertGreaterThanOrEqual(send.frame.minY, title.maxY)
        let end = photo.frame.maxY
        // Inside the field all the way: a finger that reaches the keyboard moves that, and the photos with it.
        drag(app, from: glass(app).frame.minY + 5, to: keyboard - 5)
        XCTAssertGreaterThan(photo.frame.maxY, end + 10, "The photos are still there above the words")
    }

    /// The field for a comment with everything in it. Where it touches the title, iOS lays what scrolls below the title,
    /// but the glass around it ends there.
    private func glass(_ app: XCUIApplication) -> XCUIElement {
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        return app.scrollViews.containing(NSPredicate(format: "elementType IN %@", types)).firstMatch
    }

    private func drag(_ app: XCUIApplication, from start: CGFloat, to end: CGFloat) {
        let screen = app.window.coordinate(withNormalizedOffset: .zero), x = app.window.frame.midX
        screen.withOffset(CGVector(dx: x, dy: start))
            .press(forDuration: 0.05, thenDragTo: screen.withOffset(CGVector(dx: x, dy: end)))
    }

    /// Letters that are no character yet are sent as they stand there, and do not come back with the next one.
    func testLettersThatWereSentDoNotComeBack() throws {
        continueAfterFailure = false
        let name = "comment-empty"
        try skipUnlessWanted(name, in: "Comment")
        let app = try ScreenRecorder("\(name)-measured", scene: "Comment/empty").app, field = field(app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.startWriting()
        pause(1)
        for key in ["ㄋ", "ㄧ", "三聲、"] { app.keys[key].firstMatch.tap() }
        pause(1)
        app.buttons["傳送"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["ㄋㄧˇ"].firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        app.keys["ㄅ"].firstMatch.tap()
        XCTAssertTrue(becomesTrue { field.value as? String == "ㄅ" }, "The field says \(field.value ?? "nothing")")
    }

    /// Nor those of a reply: whoever sends it, or goes back, has the field for everybody again.
    func testLettersOfAReplyStayInIt() throws {
        continueAfterFailure = true
        try skipUnlessWanted("reply-trial", in: "none")
        let trial = try ScreenRecorder("reply-trial", scene: "Comment/answering"), app = trial.app
        defer { try? trial.finish() }
        let menu = app.buttons["林以澄的留言選項"].firstMatch
        // The letters of the first time are still there the second time.
        for (way, keys, words) in [("關閉", ["ㄋ", "ㄧ", "三聲、"], "ㄋㄧˇ"), ("傳送回覆", ["ㄇ", "ㄚ"], "ㄋㄧˇㄇㄚ")] {
            XCTAssertTrue(menu.waitForExistence(timeout: 10), app.debugDescription)
            menu.tap()
            app.buttons["回覆"].firstMatch.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
            pause(1)
            for key in keys { app.keys[key].firstMatch.tap() }
            XCTAssertTrue(becomesTrue { field(app).value as? String == words }, "\(way): \(field(app).value ?? "nothing")")
            app.buttons[way].firstMatch.tap()
            pause(1)
            field(app).startWriting()
            app.keys["ㄅ"].firstMatch.tap()
            try trial.shoot("after-\(keys.count)")
            let isOnlyThat = becomesTrue { field(app).value as? String == "ㄅ" }
            XCTAssertTrue(isOnlyThat, "After \(way) everybody would get \(field(app).value ?? "nothing")")
            app.keys["刪除"].firstMatch.tap()
        }
    }

    func testFieldForACommentGrows() throws {
        let app = try open("answering")
        let field = field(app), glass = glass(app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.write("星期五")
        XCTAssertTrue(app.buttons["傳送"].firstMatch.waitForExistence(timeout: 5))
        var heights = [glass.frame.height]
        for more in [1, 1, 1, 1, 30, 10] {
            field.typeText(String(repeating: "\n帶梯子", count: more))
            pause(1)
            heights.append(glass.frame.height)
        }
        let title = app.navigationBars.firstMatch.frame.maxY
        print("COMMENT FIELD \(heights), from \(glass.frame.minY), below the title at \(title)")
        for line in 1...4 {
            XCTAssertGreaterThan(heights[line], heights[line - 1] + 10, "Line \(line + 1) makes it higher")
        }
        XCTAssertEqual(heights[6], heights[5], accuracy: 0.7, "Without room for more it scrolls")
        XCTAssertEqual(field.frame.maxY, glass.frame.maxY, accuracy: 12, "The line that is written stays in sight")
        // Its first line, once nothing is above it any more.
        for _ in 0..<12 {
            let before = field.frame.minY
            drag(app, from: title + 30, to: glass.frame.maxY - 20)
            if field.frame.minY == before { break }
        }
        print("COMMENT FIELD begins at \(field.frame.minY)")
        XCTAssertGreaterThanOrEqual(field.frame.minY, title, "It stays below the title")
        XCTAssertLessThan(field.frame.minY, title + 60, "It uses the room up to the title")
    }
}
