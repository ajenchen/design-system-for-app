import SpecRecorderTesting
import XCTest

/// What is wrong in iOS and no picture can show.
@MainActor
final class IOSFaultTests: XCTestCase {
    /// `Slider` with `enabledBounds` ends the app. When Apple has repaired it, the expected failure does not come and
    /// this test fails: then the warning in Slider.spec.md goes.
    func testSliderWithBounds() throws {
        try skipUnlessWanted("iosfaults-slider-bounds", in: "IOSFaults")
        let recorder = try ScreenRecorder("iosfaults-slider-bounds-test", scene: "IOSFaults/slider-bounds")
        let button = recorder.app.buttons["只能選到12歲"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTExpectFailure("iOS closes the app")
        button.tap()
        XCTAssertTrue(recorder.app.sliders.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(recorder.app.state, .runningForeground)
    }

    /// A button of Apple that was made in light stays black when its page turns dark, and nobody sees it there. When
    /// Apple has repaired it, the expected failure does not come and this test fails: then `.id(colorScheme)` goes.
    func testAppleButtonInDark() throws {
        let name = "iosfaults-apple-button"
        try skipUnlessWanted(name, in: "IOSFaults")
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-measured", scene: "IOSFaults/apple-button\(page)")
            try recorder.restart(.dark)
            let button = recorder.app.buttons.matching(NSPredicate(format: "label CONTAINS 'Apple'")).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), recorder.app.debugDescription)
            let picture = try Picture(recorder), frame = button.frame
            let above = CGRect(x: frame.minX, y: frame.minY - 20, width: 20, height: 10)
            XCTAssertTrue(picture.isDark(in: above), "The page has not turned dark")
            // Half page and half button, without its words.
            let edge = CGRect(x: frame.minX - 10, y: frame.midY - 5, width: 20, height: 10)
            let isSeen = { XCTAssertGreaterThan(picture.contrast(in: edge), 3, "Nobody sees the button") }
            if page.isEmpty { XCTExpectFailure("iOS leaves it black", failingBlock: isSeen) } else { isSeen() }
        }
    }

    /// Can people write a name of three lines in the title of a section? When Apple has repaired it, the expected
    /// failure does not come and this test fails: then in `ItemHeader` a name that can be changed needs no row. On the
    /// same page with the name in such a row the same hand has to write all of it every time.
    func testWritingInTitle() throws {
        let name = "iosfaults-writing-in-title"
        try skipUnlessWanted(name, in: "IOSFaults")
        let words = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。"
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-walk", scene: "IOSFaults/writing-in-title\(page)")
            let field = recorder.app.descendants(matching: .any)
                .matching(NSPredicate(format: "elementType IN %@", types)).firstMatch
            var isWritten = true
            // It was so 20 times of 20. In case iOS does it only most of the time, one good time proves nothing.
            for time in 0..<3 where isWritten {
                if time > 0 { try recorder.restart() }
                XCTAssertTrue(field.waitForExistence(timeout: 20), recorder.app.debugDescription)
                field.write(words)
                pause(1)
                isWritten = (field.value as? String)?.contains(words) == true
            }
            try recorder.shoot("written")
            let isComplete = { XCTAssertTrue(isWritten, "What was written after the keyboard went away is lost") }
            if page.isEmpty {
                XCTExpectFailure("iOS puts the keyboard away", failingBlock: isComplete)
            } else {
                isComplete()
            }
            try recorder.finish()
        }
    }

    /// Do the number keys go when somebody scrolls, as Apple says of a form? When Apple has repaired it, the expected
    /// failure does not come and this test fails: then no form needs `.scrollDismissesKeyboard(.immediately)`.
    func testNumberKeys() throws {
        let name = "iosfaults-number-keys"
        try skipUnlessWanted(name, in: "IOSFaults")
        let recorder = try ScreenRecorder("\(name)-walk", scene: "IOSFaults/number-keys")
        let isClosed = recorder.app.closesKeyboardByScrolling()
        try recorder.shoot("end")
        let goes = { XCTAssertTrue(isClosed, "The number keys stay") }
        XCTExpectFailure("iOS leaves them there", failingBlock: goes)
        try recorder.finish()
    }

    /// Does every chosen row hear that its ground is blue now? "Views like `List` and `Table` [...] will automatically update
    /// the background prominence of foreground views." When Apple has repaired it, the expected failure does not come and
    /// this test fails: then `RowCell` does not have to look at the ground of each row.
    func testChosenRows() throws {
        let name = "iosfaults-chosen-rows"
        try skipUnlessWanted(name, in: "IOSFaults", devices: ["ipad", "duo"], iphone: false)
        let recorder = try ScreenRecorder("\(name)-walk", scene: "IOSFaults/chosen-rows"), app = recorder.app
        let rows = ["三腳架", "投影機", "露營燈"].map { app.row($0) }
        XCTAssertTrue(rows[0].waitForExistence(timeout: 10), app.debugDescription)
        rows.forEach { $0.tap() }
        XCTAssertTrue(app.staticTexts["已選取3件"].waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("chosen")
        let picture = try Picture(recorder)
        for row in rows {
            let ground = CGRect(x: row.frame.midX, y: row.frame.maxY - 8, width: 20, height: 4)
            XCTAssertTrue(picture.isColored(in: ground), "iOS has not made it blue, so this proves nothing")
        }
        let isOnBlue = NSPredicate(format: "label CONTAINS '底色深'")
        let heard = rows.filter { $0.descendants(matching: .any).matching(isOnBlue).firstMatch.exists }.count
        print("CHOSEN \(heard) of \(rows.count) rows hear it")
        XCTAssertGreaterThan(heard, 0, "None of them hears it")
        let all = { XCTAssertEqual(heard, rows.count, "A row on blue hears nothing of it") }
        XCTExpectFailure("iOS tells only the one that was tapped last", failingBlock: all)
        try recorder.finish()
    }

    /// Can people read the last row of a list that is a little too long for the screen? When Apple has repaired it, the
    /// expected failure does not come and this test fails: then what `BarAboveList` adds below the last row goes.
    func testListComesBack() throws {
        let name = "iosfaults-list-comes-back"
        try skipUnlessWanted(name, in: "IOSFaults")
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-walk", scene: "IOSFaults/list-comes-back\(page)")
            let app = recorder.app
            XCTAssertTrue(app.staticTexts["借出前先檢查一次"].firstMatch.waitForExistence(timeout: 10))
            try recorder.shoot("start")
            // iOS does it most of the time, not every time, and on a slow Mac not after every kind of movement.
            var last: CGFloat = 0, free: CGFloat = 0
            let movements: [XCUIGestureVelocity] = [.fast, .default, .slow, 3_000]
            for velocity in movements + movements where last <= free + 1 {
                app.window.swipeDown()
                app.flickUp(velocity)
                pause(1)
                // The glass of the search field begins 20 above it.
                free = app.searchFields.firstMatch.frame.minY - 20
                last = app.cells.containing(.staticText, identifier: "最後一列").firstMatch.frame.maxY
            }
            try recorder.shoot("end")
            let isRead = { XCTAssertLessThanOrEqual(last, free + 1, "Nobody can read the last row") }
            if page.isEmpty { XCTExpectFailure("iOS lets the list come back", failingBlock: isRead) } else { isRead() }
            try recorder.finish()
        }
    }
}
