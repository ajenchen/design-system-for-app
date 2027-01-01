import SpecRecorderTesting
import XCTest

/// What is wrong in iOS and no picture can show.
@MainActor
final class IOSFaultTests: XCTestCase {
    /// `Slider` with `enabledBounds` ends the app. When Apple has repaired it, the expected failure does not come and
    /// this test fails: then the warning in Slider.spec.md goes.
    func testSliderWithBounds() throws {
        try XCTSkipUnless(
            ScreenRecorder.isWanted("iosfaults-slider-bounds", in: "IOSFaults"), "This run does not record it"
        )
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
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "IOSFaults"), "This run does not record it")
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
    /// failure does not come and this test fails: then `ItemHeader` needs no row for a name that can be changed. Until
    /// then that row stands where iOS puts such a title.
    func testWritingInTitle() throws {
        let name = "iosfaults-writing-in-title"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "IOSFaults"), "This run does not record it")
        let words = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。"
        var places: [(title: CGRect, card: CGRect)] = []
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-walk", scene: "IOSFaults/writing-in-title\(page)")
            let app = recorder.app
            let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
            let field = app.descendants(matching: .any)
                .matching(NSPredicate(format: "elementType IN %@", types)).firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
            let card = app.cells.containing(.staticText, identifier: "集合地點").firstMatch.frame
            places.append((field.frame, card))
            print("PLACE \(page) title \(field.frame), card \(card)")
            field.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
            app.typeText(words)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            let isWritten = {
                XCTAssertTrue(app.keyboards.firstMatch.exists, "The keyboard went away")
                XCTAssertEqual((field.value as? String)?.contains(words), true, "\(field.value ?? "")")
            }
            if page.isEmpty {
                XCTExpectFailure("iOS puts the keyboard away", failingBlock: isWritten)
            } else {
                isWritten()
            }
            try recorder.shoot("written")
            try recorder.finish()
        }
        XCTAssertEqual(places[1].title.minX, places[0].title.minX, accuracy: 1, "Where the title of iOS begins")
        XCTAssertEqual(places[1].title.minY, places[0].title.minY, accuracy: 1, "As high as the title of iOS")
        XCTAssertEqual(places[1].card.minY, places[0].card.minY, accuracy: 1, "The card stays where it is")
    }

    /// Can people read the last row of a list that is a little too long for the screen? When Apple has repaired it, the
    /// expected failure does not come and this test fails: then what `BarAboveList` adds below the last row goes.
    func testListComesBack() throws {
        let name = "iosfaults-list-comes-back"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "IOSFaults"), "This run does not record it")
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-walk", scene: "IOSFaults/list-comes-back\(page)")
            let app = recorder.app
            XCTAssertTrue(app.staticTexts["借出前先檢查一次"].firstMatch.waitForExistence(timeout: 10))
            try recorder.shoot("start")
            let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.75))
            let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
            try recorder.shoot("end")
            // The glass of the search field begins 20 above it.
            let free = app.searchFields.firstMatch.frame.minY - 20
            let last = app.cells.containing(.staticText, identifier: "最後一列").firstMatch.frame.maxY
            let isRead = { XCTAssertLessThanOrEqual(last, free + 1, "Nobody can read the last row") }
            if page.isEmpty { XCTExpectFailure("iOS lets the list come back", failingBlock: isRead) } else { isRead() }
            try recorder.finish()
        }
    }
}
