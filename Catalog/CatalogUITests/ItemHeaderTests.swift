import SpecRecorderTesting
import XCTest

/// The name of a page stands in the bar only while that of the header is out of sight, as in Settings, General.
@MainActor
final class ItemHeaderTests: XCTestCase {
    func testNameStandsOnce() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-name-once", in: "ItemHeader", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("itemheader-name-once", scene: "ItemHeader/thing").app
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        let atRest = try nameInBar(of: app, "at rest")
        list.swipeUp(velocity: .fast)
        let below = try nameInBar(of: app, "scrolled")
        for _ in 0..<4 { list.swipeDown(velocity: .fast) }
        let again = try nameInBar(of: app, "back at the top")
        XCTAssertEqual([atRest, below, again], [false, true, false], "Is the name in the bar?")
    }

    /// The numbers are from Apple's picture of the page of an app in the App Store, which the simulator does not have.
    /// One point is what can be read there: https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios
    func testStandsAsInTheAppStore() throws {
        let isWanted = try ScreenRecorder.isWanted("itemheader-get", in: "ItemHeader", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("itemheader-get", scene: "ItemHeader/thing")
        let list = recorder.app.collectionViews.firstMatch
        let button = list.buttons["借用"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20), recorder.app.debugDescription)
        let name = list.staticTexts["三腳架"].firstMatch.frame
        let line = list.staticTexts["一次最多借7天"].firstMatch.frame
        let card = list.cells.containing(.staticText, identifier: "取件地點").firstMatch.frame
        XCTAssertEqual(name.minX - card.minX, 118 + 16, accuracy: 1, "From the edge of the cards: picture and gap")
        XCTAssertEqual(line.minY - name.maxY, 4, accuracy: 1, "The line below the name")
        XCTAssertEqual(button.frame.maxY - name.minY, 118, accuracy: 1, "From the top of the picture to its lower edge")
        XCTAssertEqual(button.frame.minX, name.minX, accuracy: 1, "The button begins where the name does")
        // On an open iPhone Duo there is no bar above it.
        let bar = recorder.app.navigationBars.firstMatch
        if bar.exists {
            XCTAssertEqual(name.minY - bar.frame.maxY, 10, accuracy: 1, "Below the bar: `testNameIsWrittenInPlace`")
        }
        let first = list.cells.containing(.staticText, identifier: "狀態").firstMatch.frame
        XCTAssertEqual(first.minY - button.frame.maxY, 35, accuracy: 1, "As far from the cards as they from each other")
        button.tap()
        XCTAssertTrue(list.buttons["歸還"].firstMatch.waitForExistence(timeout: 5), "It says what comes next")
        try recorder.shoot("got")
        try recorder.finish()
    }

    /// The name is never cut: it begins at the top of the picture, and the button gives way.
    func testLongNameMovesTheButton() throws {
        let isWanted = try ScreenRecorder.isWanted("itemheader-long-name", in: "ItemHeader")
        try XCTSkipUnless(isWanted, "This run does not record it")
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

    func testNameKeepsTheKeyboard() throws {
        let isWanted = try ScreenRecorder.isWanted("itemheader-often", in: "ItemHeader")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let lost = try ScreenRecorder("itemheader-often", scene: "ItemHeader/write").timesWithoutKeyboard(of: 20)
        XCTAssertEqual(lost, [], "The keyboard went away")
    }

    /// On a folded iPhone Duo a long name has more lines. Opened again it has as many as at first, with no empty ones.
    func testNameCountsItsLinesAnew() throws {
        let isWanted = try ScreenRecorder.isWanted("itemheader-folded", in: "ItemHeader", devices: ["duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("itemheader-folded", scene: "ItemHeader/write")
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        let name = recorder.app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND elementType IN %@", "標題", types)).firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 20), recorder.app.debugDescription)
        let card = recorder.app.cells.containing(.staticText, identifier: "集合地點").firstMatch.frame
        XCTAssertEqual(recorder.app.images["leaf"].firstMatch.frame.minX, card.minX, accuracy: 1, "Where the cards begin")
        XCTAssertEqual(name.frame.maxX, card.maxX, accuracy: 1, "As wide as the cards")
        name.write("和堆肥工作坊，帶一盆自己種的香草回家", at: CGVector(dx: 0.97, dy: 0.97))
        let open = name.frame.height
        try recorder.turnHinge(to: 0)
        XCTAssertGreaterThan(name.frame.height, open + 10, "The narrow screen needs more lines: \(recorder.app.debugDescription)")
        try recorder.turnHinge(to: 180)
        XCTAssertEqual(name.frame.height, open, accuracy: 1, "It has kept the lines of the narrow screen")
    }

    /// A symbol begins where the cards below begin, however wide it is, and at the largest text, where it stands above
    /// the name, too. In a column for symbols a wide one once stood out of it to the left.
    func testSymbolBeginsWhereTheCardsBegin() throws {
        let isWanted = try ScreenRecorder.isWanted("itemheader-symbol", in: "ItemHeader")
        try XCTSkipUnless(isWanted, "This run does not record it")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("itemheader-symbol", scene: "List/reports")
        let app = recorder.app
        for (report, symbol) in [("冷氣在滴水", "fan"), ("投影機開不了，換過燈泡也一樣，星期五的講座要用", "videoprojector")] {
            for look in [ScreenRecorder.Look.standard, .largest] {
                try recorder.restart(look)
                let row = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", report)).firstMatch
                XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
                // At the largest text most of a long name is below the screen.
                row.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.05)).tap()
                let card = app.cells.containing(.staticText, identifier: "優先順序").firstMatch
                XCTAssertTrue(card.waitForExistence(timeout: 20), app.debugDescription)
                let picture = app.images.matching(NSPredicate(format: "identifier BEGINSWITH %@", symbol)).onTop.frame
                let name = app.staticTexts.matching(identifier: report).onTop.frame
                print("PLACE \(symbol) \(look): \(picture), name \(name), card \(card.frame)")
                XCTAssertEqual(picture.minX, card.frame.minX, accuracy: 1, "\(symbol), \(look): not beside the cards")
                if look == .standard {
                    XCTAssertEqual(name.minX - picture.maxX, 16, accuracy: 1, "\(symbol): as far as in a row of iOS")
                } else {
                    XCTAssertEqual(picture.minX, name.minX, accuracy: 1, "\(symbol): where the name begins")
                }
            }
        }
    }

    /// A tap on the name begins to write there, and goes on when the name needs more lines: in `itemheader-write` the
    /// keyboard once went away in the third line. The button in the bar appears with the cursor and puts it away.
    func testNameIsWrittenInPlace() throws {
        let isWanted = try ScreenRecorder.isWanted("itemheader-written", in: "ItemHeader")
        try XCTSkipUnless(isWanted, "This run does not record it")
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
        let symbol = app.images["leaf"].firstMatch.frame
        XCTAssertEqual(symbol.minX, card.minX, accuracy: 1, "It begins where the card below begins")
        XCTAssertEqual(before.minX - symbol.maxX, 16, accuracy: 1, "As far from the name as in a row")
        // A name that nobody can change stands as high: `testStandsAsInTheAppStore`.
        XCTAssertEqual(before.minY - app.navigationBars.firstMatch.frame.maxY, 10, accuracy: 1, "Below the bar")
        let line = app.staticTexts["每個月第一個星期六"].firstMatch.frame
        let first = app.cells.containing(.datePicker, identifier: nil).firstMatch.frame
        XCTAssertEqual(first.minY - line.maxY, 35, accuracy: 1, "As far from the cards as they from each other")
        XCTAssertEqual(before.maxX, card.maxX, accuracy: 1, "As wide as the cards")
        name.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5), app.debugDescription)
        let writing = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "標題")).firstMatch
        XCTAssertEqual(writing.frame.minX, before.minX, accuracy: 0.5, "Nothing moves")
        XCTAssertEqual(writing.frame.height, before.height, accuracy: 0.5, "Nothing moves")
        let words = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。"
        app.typeText(words)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertTrue(app.keyboards.firstMatch.exists, "The keyboard went away: \(writing.value ?? "")")
        XCTAssertGreaterThan(writing.frame.height, before.height * 3, "The name needs more lines")
        guard done.exists else { return XCTFail("Nobody writes any more: \(app.debugDescription)") }
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(done.exists)
        XCTAssertEqual((writing.value as? String)?.contains(words), true, app.debugDescription)
        try recorder.shoot("written")
        // A picture takes the keyboard away, so the one of the writing comes last.
        writing.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("writing")
        try recorder.finish()
    }

    /// Whether something is drawn where the bar has its title.
    private func nameInBar(of app: XCUIApplication, _ moment: String) throws -> Bool {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
        let bar = app.navigationBars.firstMatch
        let middle = bar.frame.insetBy(dx: bar.frame.width / 4, dy: 8)
        let pieces = try Picture(app.screenshot().image, width: app.window.frame.width).pieces(in: middle)
        let texts = bar.staticTexts.allElementsBoundByIndex.map { "\($0.label) \($0.frame)" }
        print("NAME \(moment): drawn \(pieces), in the tree \(texts)")
        return !pieces.isEmpty
    }
}
