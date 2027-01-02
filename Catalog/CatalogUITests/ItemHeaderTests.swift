import SpecRecorderTesting
import XCTest

/// The name of a page stands in the bar only while that of the header is out of sight, as in Settings, General.
@MainActor
final class ItemHeaderTests: XCTestCase {
    func testNameStandsOnce() throws {
        try checkNameStandsOnce("thing", on: ["ipad", "duo"])
    }

    /// A name that can be changed is a row, and a list takes a row away once nobody sees it.
    func testWrittenNameStandsOnce() throws {
        try checkNameStandsOnce("write", on: [])
    }

    private func checkNameStandsOnce(_ example: String, on devices: [String]) throws {
        continueAfterFailure = true
        try skipUnlessWanted("itemheader-\(example)", in: "ItemHeader", devices: devices)
        let recorder = try ScreenRecorder("itemheader-\(example)-name-once", scene: "ItemHeader/\(example)")
        // An iPad shows all of the page at once, except with the largest text.
        try recorder.restart(.largest)
        let app = recorder.app
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        let atRest = nameInBar(of: app, "at rest")
        list.swipeUp(velocity: .fast)
        pull(app, by: 60)
        let below = nameInBar(of: app, "scrolled")
        for _ in 0..<4 { list.swipeDown(velocity: .fast) }
        let again = nameInBar(of: app, "back at the top")
        XCTAssertEqual([atRest, below, again], [false, true, false], "Is the name in the bar?")
    }

    /// The numbers are from Apple's picture of the page of an app in the App Store, which the simulator does not have.
    /// One point is what can be read there: https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios
    func testStandsAsInTheAppStore() throws {
        try skipUnlessWanted("itemheader-thing", in: "ItemHeader", devices: ["ipad", "duo"])
        let recorder = try ScreenRecorder("itemheader-get", scene: "ItemHeader/thing")
        let list = recorder.app.collectionViews.firstMatch
        let button = list.buttons["借用"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20), recorder.app.debugDescription)
        let name = list.staticTexts["三腳架"].firstMatch.frame
        let line = list.staticTexts["一次最多借7天"].firstMatch.frame
        let card = list.cells.containing(.staticText, identifier: "取件地點").firstMatch.frame
        let bar = recorder.app.navigationBars.firstMatch.frame
        XCTAssertEqual(name.minY - bar.maxY, 10, accuracy: 1, "Below the bar, which is there without a name too")
        XCTAssertEqual(name.minX - card.minX, 118 + 16, accuracy: 1, "From the edge of the cards: picture and gap")
        XCTAssertEqual(line.minY - name.maxY, 4, accuracy: 1, "The line below the name")
        XCTAssertEqual(button.frame.maxY - name.minY, 118, accuracy: 1, "From the top of the picture to its lower edge")
        XCTAssertEqual(button.frame.minX, name.minX, accuracy: 1, "The button begins where the name does")
        let first = list.cells.containing(.staticText, identifier: "狀態").firstMatch.frame
        XCTAssertEqual(first.minY - button.frame.maxY, 35, accuracy: 1, "As far from the cards as they from each other")
        button.tap()
        XCTAssertTrue(list.buttons["歸還"].firstMatch.waitForExistence(timeout: 5), "It says what comes next")
        try recorder.shoot("got")
        try recorder.finish()
    }

    /// The name is never cut: it begins at the top of the picture, and the button gives way.
    func testLongNameMovesTheButton() throws {
        try skipUnlessWanted("itemheader-long", in: "ItemHeader")
        let app = try ScreenRecorder("itemheader-long-name", scene: "ItemHeader/long").app
        let list = app.collectionViews.firstMatch
        let button = list.buttons["報名"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
        let name = list.staticTexts["屋頂菜園換土和堆肥工作坊，帶一盆自己種的香草回家"].firstMatch.frame
        let line = list.staticTexts["屋頂菜園"].firstMatch.frame
        XCTAssertGreaterThan(name.height, 60, "At least three lines")
        XCTAssertGreaterThanOrEqual(button.frame.minY - line.maxY, 7.5, "The button is below the words")
        XCTAssertGreaterThan(button.frame.maxY - name.minY, 118, "It has moved below the lower edge of the picture")
    }

    /// On an open iPhone Duo iOS takes the bar away and brings it back while people scroll. The page stays under the finger
    /// meanwhile: every step is as long as the first one, away and back. A row tells it, because a list takes the name away
    /// once nobody sees it. iOS decides with which step back the bar comes; then it has the name.
    func testPageStaysUnderTheFinger() throws {
        try skipUnlessWanted("itemheader-thing", in: "ItemHeader", devices: ["duo"], iphone: false)
        for (example, text) in [("thing", "取件地點"), ("write", "集合地點")] {
            let app = try ScreenRecorder("itemheader-\(example)-finger", scene: "ItemHeader/\(example)").app
            let row = app.staticTexts[text].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
            let top = row.frame.minY
            var place = top, steps: [CGFloat] = [], hadName = false
            func move(by distance: CGFloat) {
                var new = place
                // A simulator that stops for a moment loses a whole pull, on a page of iOS alone too. A page that holds on to
                // its place does so the second time as well.
                for _ in 0..<2 where new == place {
                    pull(app, by: distance)
                    pause(0.5)
                    new = row.frame.minY
                }
                // With the finger, whichever way that goes.
                steps.append(distance < 0 ? place - new : new - place)
                place = new
                let hasName = !namesInBar(of: app).isEmpty
                if distance > 0, hasName { hadName = true }
                print("FINGER \(example) \(distance): \(new), the bar has a name: \(hasName)")
            }
            for _ in 0..<6 { move(by: -30) }
            for _ in 0..<16 where abs(place - top) > 1 { move(by: 30) }
            XCTAssertTrue(hadName, "\(example): the bar had no name on the way back, \(steps)")
            XCTAssertEqual(namesInBar(of: app), [], "\(example): the name stands there twice after \(steps)")
            // A list moves once the finger has moved a little, so a step is shorter than that of the finger.
            XCTAssertTrue((10...31).contains(steps[0]), "\(example): the first step is \(steps[0]) long")
            // The last one ends at the top.
            for step in steps.dropLast() { XCTAssertEqual(step, steps[0], accuracy: 6, "\(example): it jumps, \(steps)") }
            XCTAssertLessThan(steps[steps.count - 1], steps[0] + 6, "\(example): it jumps at the top, \(steps)")
            XCTAssertEqual(place, top, accuracy: 1, "\(example): it does not come back to the top")
        }
    }

    /// On a folded iPhone Duo a long text has more lines. Opened again it has as many as at first, with no empty ones, and
    /// whoever writes goes on as in a field of iOS. The three are the ways in which a field of several lines stands in a
    /// row: a name, a text in a form, a comment. A field of iOS alone does the same beside them and keeps its lines. When Apple
    /// has repaired it, the expected failure does not come and this test fails: then `StaysInSight` counts no lines.
    func testFieldsCountTheirLinesAnew() throws {
        // These pages are not recorded on the open iPhone Duo, so this goes with one that is.
        try skipUnlessWanted("itemheader-thing", in: "ItemHeader", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("itemheader-folded", scene: "ItemHeader/write")
        var writing = ["標題": try fold(around: "標題", in: recorder)]
        for (scene, field) in [("TextEditor/in-form", "給櫃台的備註"), ("Comment/editing", "帶延長線，兩條。")] {
            try recorder.restart(scene: scene)
            writing[field] = try fold(around: field, in: recorder)
        }
        try recorder.restart(scene: "RichText/long-prompt")
        let ios = try fold(around: "iOS", in: recorder, isOurs: false)
        for (field, ours) in writing { XCTAssertEqual(ours, ios, "\(field): keyboard and cursor as in a field of iOS") }
    }

    /// Writes into a field, folds the phone and opens it again.
    ///
    /// - Parameter name: The label of the field, or what is written in it.
    /// - Returns: Whether the keyboard and the cursor are there each time, and where a letter goes after that.
    private func fold(around name: String, in recorder: ScreenRecorder, isOurs: Bool = true) throws -> [String] {
        let app = recorder.app, words = "和堆肥工作坊，帶一盆自己種的香草回家，下雨就改在木工坊做木箱。"
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        let field = app.descendants(matching: .any).matching(
            NSPredicate(format: "elementType IN %@ AND (label == %@ OR value BEGINSWITH %@)", types, name, name)
        ).firstMatch
        var seen: [String] = [], isWriting = false
        func look(_ moment: String) {
            // The keyboard may go and come back while the display changes.
            pause(1.5)
            let hasCursor = field.value(forKey: "hasKeyboardFocus") as? Bool == true, keyboard = app.keyboards.firstMatch.exists
            isWriting = hasCursor && keyboard
            seen.append("\(moment): cursor \(hasCursor), keyboard \(keyboard)")
        }
        XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
        field.write(words, at: CGVector(dx: 0.97, dy: 0.97))
        look("before")
        let open = field.frame.height
        // The display changes before the page on it is done.
        try recorder.turnHinge(to: 0)
        XCTAssertTrue(becomesTrue { field.frame.height > open + 10 }, "\(name): the narrow screen needs more lines")
        look("folded")
        try recorder.turnHinge(to: 180)
        let isBack = becomesTrue { abs(field.frame.height - open) <= 1 }
        let hasItsLines = {
            XCTAssertTrue(isBack, "\(name): \(field.frame.height) high, and \(open) before it was folded")
        }
        if isOurs { hasItsLines() } else { XCTExpectFailure("iOS keeps the lines", failingBlock: hasItsLines) }
        look("open")
        XCTAssertEqual((field.value as? String)?.hasSuffix(words), true, "\(name): what was written is gone")
        if isWriting { app.typeText("好") }
        seen.append("the text ends with \((field.value as? String ?? "").suffix(3))")
        print("FOLDED \(name): \(seen)")
        return seen
    }

    /// A tap on the name begins to write there, and goes on when the name needs more lines: in `itemheader-write` the
    /// keyboard once went away in the third line. The button in the bar appears with the cursor and puts it away.
    func testNameIsWrittenInPlace() throws {
        try skipUnlessWanted("itemheader-write", in: "ItemHeader")
        let recorder = try ScreenRecorder("itemheader-written", scene: "ItemHeader/write")
        let app = recorder.app
        let name = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ AND value == %@", "標題", "屋頂菜園換土")
        ).firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 20), app.debugDescription)
        let done = app.navigationBars.buttons["完成"].firstMatch
        XCTAssertFalse(done.exists)
        let before = name.frame
        let card = app.cells.containing(.staticText, identifier: "集合地點").firstMatch.frame
        // A symbol has a little room of its own on both sides.
        let symbol = app.images["leaf"].firstMatch.frame, room = symbol.minX - card.minX
        XCTAssertTrue((-1...3).contains(room), "It begins where the card below begins: \(room)")
        XCTAssertEqual(before.minX - symbol.maxX - room, 16, accuracy: 1, "As far from the name as in a row")
        let writing = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "標題")).firstMatch
        /// Where a name stands that nobody can change: `testStandsAsInTheAppStore`. All of its lines count.
        func expectPlace(_ moment: String) {
            let top = writing.frame.minY - app.navigationBars.firstMatch.frame.maxY
            XCTAssertEqual(top, 10, accuracy: 1, "\(moment): below the bar")
            let line = app.staticTexts["每個月第一個星期六"].firstMatch.frame
            let first = app.cells.containing(.datePicker, identifier: nil).firstMatch.frame
            XCTAssertEqual(first.minY - line.maxY, 35, accuracy: 1, "\(moment): as far as two cards from each other")
        }
        expectPlace("One line")
        XCTAssertEqual(before.maxX, card.maxX, accuracy: 1, "As wide as the cards")
        name.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(writing.frame.minX, before.minX, accuracy: 0.5, "Nothing moves")
        XCTAssertEqual(writing.frame.height, before.height, accuracy: 0.5, "Nothing moves")
        let words = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。"
        app.typeText(words)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertTrue(app.keyboards.firstMatch.exists, "The keyboard went away: \(writing.value ?? "")")
        XCTAssertGreaterThan(writing.frame.height, before.height * 3, "The name needs more lines")
        expectPlace("Several lines, while somebody writes")
        guard done.exists else { return XCTFail("Nobody writes any more: \(app.debugDescription)") }
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(done.exists)
        XCTAssertEqual((writing.value as? String)?.contains(words), true, app.debugDescription)
        expectPlace("Several lines")
        try recorder.shoot("written")
        // A picture takes the keyboard away, so the one of the writing comes last.
        writing.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("writing")
        try recorder.finish()
        // In the largest text the same words need more room than there is above the keyboard.
        try recorder.restart(.largest)
        XCTAssertTrue(writing.waitForExistence(timeout: 20), app.debugDescription)
        writing.write(words, at: CGVector(dx: 0.97, dy: 0.97))
        let keyboard = app.keyboardTop
        let isSeen = becomesTrue { app.staticTexts["每個月第一個星期六"].firstMatch.frame.minY - 4 <= keyboard }
        XCTAssertTrue(isSeen, "The line that is written is behind the keyboard: \(app.debugDescription)")
    }

    /// Scrolls slowly. Below zero the page goes up, and there an open iPhone Duo takes the bar away, on every page of iOS:
    /// 「filtersSmall」 in `ioslayout-below-cards-walk`. A little way back brings it again.
    private func pull(_ app: XCUIApplication, by distance: CGFloat) {
        let finger = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = finger.withOffset(CGVector(dx: 0, dy: distance))
        // It rests at the end, so the list does not go on by itself. That alone is not enough: after a `.slow` finger, 164 points
        // a second, the list stands still, but where the simulator stops for a moment iOS takes the same finger for 263 and lets
        // the list glide on by 131. This one is so slow that it stays below 164 then too.
        finger.press(forDuration: 0.05, thenDragTo: end, withVelocity: 50, thenHoldForDuration: 1)
    }

    private func nameInBar(of app: XCUIApplication, _ moment: String) -> Bool {
        pause(2)
        let names = namesInBar(of: app)
        print("NAME \(moment): \(names)")
        return !names.isEmpty
    }

    /// The names that people see in the bar. While its place is empty iOS says the title there all the same, as in Settings,
    /// General (`settings-general`). Nothing stands there then that is as high as a line.
    private func namesInBar(of app: XCUIApplication) -> [CGRect] {
        app.navigationBars.staticTexts.allElementsBoundByIndex.map(\.frame).filter { $0.height > 15 }
    }
}
