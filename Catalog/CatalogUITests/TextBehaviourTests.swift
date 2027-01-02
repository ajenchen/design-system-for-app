import SpecRecorderTesting
import UIKit
import XCTest

/// How text behaves in the controls of iOS. TextField, TextEditor, RichText and PeoplePicker do the same, and
/// their specifications name these tests.
///
/// A picture ends what somebody writes: afterwards no field of a form has the keyboard, those of iOS neither. So the
/// pictures come last.
@MainActor
final class TextBehaviourTests: XCTestCase {
    /// The number keys have none that closes them, so scrolling does it. iOS alone leaves them there:
    /// `IOSFaultTests.testNumberKeys`.
    func testScrollingClosesTheNumberPad() throws {
        let recorder = try show("TextField/units", as: "scrolling"), app = recorder.app
        for scene in ["TextField/units", "Stepper/typing", "SignIn/code", "FilterEditor/conditions"] {
            try recorder.restart(scene: scene)
            if scene == "FilterEditor/conditions" {
                XCTAssertTrue(app.buttons["大於或等於7天"].waitForExistence(timeout: 20), app.debugDescription)
                app.buttons["大於或等於7天"].tap()
                XCTAssertTrue(app.textFields["最長天數"].waitForExistence(timeout: 20), app.debugDescription)
                app.textFields["最長天數"].tap()
            }
            XCTAssertTrue(app.closesKeyboardByScrolling(), "\(scene)\n\(app.debugDescription)")
        }
    }

    /// The unit that iOS writes itself stands behind the number.
    func testUnitStandsBehindTheNumber() throws {
        let app = try show("TextField/ios", as: "unit-ios").app
        XCTAssertEqual(app.textFields["percent"].value as? String, "25%")
    }

    /// Our unit does the same. Deleting it does not harm the number, and what is too much is said while typing.
    func testOwnUnitStandsBehindTheNumber() throws {
        let recorder = try show("TextField/units", as: "unit"), app = recorder.app
        let field = app.textFields["名額"], tooMany = app.staticTexts["最多30人。"]
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        XCTAssertEqual(field.value as? String, "36人")
        // Behind the text: the cursor goes to its end.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(tooMany.waitForNonExistence(timeout: 5), app.debugDescription)
        app.typeText("41")
        XCTAssertTrue(tooMany.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(field.value as? String, "41")
        try recorder.shoot("too-many")
    }

    /// The name stands above the number, also where a `Stepper` leaves less room. Beside its name 120 read as 20.
    func testWholeNumberIsSeenAtTheLargestText() throws {
        let recorder = try show("Stepper/typing", as: "whole-number"), app = recorder.app
        try recorder.restart(.largest)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        let field = app.textFields.firstMatch, stepper = app.steppers.firstMatch
        let buttons = stepper.buttons.firstMatch.frame
        XCTAssertEqual([field.label, field.value as? String], ["傳單", "120張"])
        let names = [stepper.label] + stepper.buttons.allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(names, ["傳單", "傳單, 減量", "傳單, 增量"], "VoiceOver says the name once")
        let below = CGRect(
            x: field.frame.minX - 4, y: field.frame.minY, width: buttons.minX - field.frame.minX,
            height: app.cells.firstMatch.frame.maxY - field.frame.minY - 1
        )
        let number = try Picture(recorder).pieces(in: below).reduce(CGRect.null) { $0.union($1) }
        let largest = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: largest)
        let whole = ("120張" as NSString).size(withAttributes: [.font: font]).width
        XCTAssertGreaterThan(number.width, whole * 0.9, "The number is cut")
        XCTAssertLessThan(number.maxX, buttons.minX, "The number goes below the buttons")
    }

    /// A field stays one in rows that begin at the top, and keeps the keyboard when the name goes above it or back. A name
    /// above its field is no stop of its own for VoiceOver.
    func testFieldsFromTheTopAreWrittenIn() throws {
        let recorder = try show("TextField/from-top", as: "test"), app = recorder.app
        // The page has a size of text of its own, which the recorder does not reach.
        let seats = app.textFields["名額"], size = app.buttons["換字級"]
        XCTAssertTrue(seats.waitForExistence(timeout: 20), app.debugDescription)
        size.tap()
        pause(1)
        XCTAssertGreaterThan(seats.frame.height, 44, "The text is not at its largest")
        try app.performAccessibilityAudit(for: .sufficientElementDescription)
        try recorder.restart()
        for (name, words) in [("聯絡人", "許家禾"), ("名額", "12"), ("氣溫", "-5")] {
            let field = app.textFields[name]
            XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
            // With the name above it, the middle of a field is between the two.
            field.write(words, at: CGVector(dx: 0.5, dy: 0.75))
            size.tap()
            pause(1)
            XCTAssertEqual(field.value(forKey: "hasKeyboardFocus") as? Bool, true, "\(name) has lost the keyboard")
            XCTAssertEqual(field.value as? String, words)
        }
        XCTAssertTrue(app.keys["-"].exists, "Nobody can write less than zero")
    }

    /// One tap on the clear button takes away what is there, without a question.
    func testClearButtonNeedsOneTap() throws {
        let recorder = try show("TextField/ios", as: "clearing"), app = recorder.app
        let field = app.textFields["clearing"]
        XCTAssertEqual(field.value as? String, "屋頂菜園")
        field.buttons.firstMatch.tap()
        try recorder.shoot("cleared")
        XCTAssertNotEqual(field.value as? String, "屋頂菜園")
    }

    /// A tap on the name of a row does what it does in iOS's own row, beside the field and above it.
    func testTapOnTheNameOfARow() throws {
        let recorder = try show("TextField/names", as: "name-of-row"), app = recorder.app
        for look in [ScreenRecorder.Look.standard, .largest] {
            var starts: [Bool] = []
            for (scene, name) in [("TextField/ios", "折扣"), ("TextField/names", "聯絡人")] {
                try recorder.restart(look, scene: scene)
                let label = app.staticTexts[name]
                XCTAssertTrue(label.waitForExistence(timeout: 20), app.debugDescription)
                label.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                starts.append(app.keyboards.firstMatch.waitForExistence(timeout: 5))
                try recorder.shoot("\(look.rawValue)-\(scene.suffix(3) == "ios" ? "ios" : "ours")")
            }
            print("NAME at \(look.rawValue): iOS starts to write: \(starts[0]), ours: \(starts[1])")
            XCTAssertEqual(starts[1], starts[0], "\(look.rawValue)")
        }
    }

    /// The formats of iOS are in the menu of the selected text.
    func testSelectedTextHasTheFormatsOfIOS() throws {
        let recorder = try show("RichText/writing", as: "format"), app = recorder.app
        selectAWord(in: app)
        openInMenu("格式", of: app)
        for name in ["粗體", "斜體", "底線"] {
            XCTAssertTrue(command(name, in: app).waitForExistence(timeout: 5), "\(name)\n\(app.debugDescription)")
        }
        try recorder.shoot("menu")
        command("底線", in: app).tap()
        try recorder.shoot("underlined")
    }

    /// The panel of iOS, behind 「更多」 of the formats, has the lists.
    func testPanelOfIOSStartsAList() throws {
        let recorder = try show("RichText/empty", as: "panel"), app = recorder.app
        let editor = app.textViews["借用須知"], panel = app.navigationBars["格式"]
        let more = first("label BEGINSWITH '更多' OR label BEGINSWITH '顯示更多'", in: app)
        let list = first("label CONTAINS '列表' OR label CONTAINS '清單' OR label CONTAINS '項目符號'", in: app)
        let select = { (words: String, x: CGFloat) in
            self.begin(editor, in: app)
            app.typeText(words)
            self.place(CGVector(dx: x, dy: 10), in: editor).doubleTap()
            self.openInMenu("格式", of: app)
        }
        let open = {
            XCTAssertTrue(more.waitForExistence(timeout: 5), app.debugDescription)
            more.tap()
            XCTAssertTrue(panel.waitForExistence(timeout: 5), app.debugDescription)
        }
        let step = { (keys: XCUIElement.KeyModifierFlags, stored: String) in
            app.typeKey("z", modifierFlags: keys)
            XCTAssertTrue(app.staticTexts[stored].waitForExistence(timeout: 5), "\(stored)\n\(app.debugDescription)")
        }
        // Taken back, and done again.
        let close = { (before: String, after: String) in
            panel.buttons["關閉"].tap()
            XCTAssertTrue(panel.waitForNonExistence(timeout: 5), app.debugDescription)
            self.place(CGVector(dx: 120, dy: 10), in: editor).tap()
            XCTAssertTrue(app.staticTexts[after].waitForExistence(timeout: 5), app.debugDescription)
            step(.command, before)
            step([.command, .shift], after)
        }
        select("手套", 10)
        try recorder.shoot("menu")
        open()
        XCTAssertFalse(app.toolbars.buttons["格式"].exists, "The bar stays above the panel")
        try recorder.shoot("open")
        print("PANEL \(app.debugDescription)")
        XCTAssertTrue(list.waitForExistence(timeout: 5), "The panel has no lists")
        list.tap()
        try recorder.shoot("listed")
        app.descendants(matching: .any)["list.number"].firstMatch.tap()
        try recorder.shoot("numbered")
        close("• 手套", "1. 手套")
        // Two steps further back nothing is left of the list, and in the end nothing at all, not even a marker.
        for stored in ["• 手套", "手套"] { step(.command, stored) }
        let text = { (editor.value as? String ?? "").trimmingCharacters(in: .whitespaces) }
        for _ in 0..<3 where !text().isEmpty {
            app.typeKey("z", modifierFlags: .command)
            pause(0.5)
        }
        XCTAssertEqual(text(), "")
        XCTAssertFalse(app.staticTexts["• "].exists, app.debugDescription)
        // It ends a list too. What iOS notes of that may have the space for the marker in it.
        try recorder.restart()
        select("- 手套", 40)
        open()
        app.descendants(matching: .any)["list.dash"].firstMatch.tap()
        close("- 手套", "手套")
    }

    /// While somebody writes, 「格式」 is above the keyboard, as in Mail. It opens the panel of iOS, and afterwards the
    /// text has the keyboard again. The app gets what was chosen.
    func testFormatButtonOpensThePanel() throws {
        let recorder = try show("RichText/empty", as: "format-button"), app = recorder.app
        let editor = app.textViews["借用須知"], keyboard = app.keyboards.firstMatch
        let button = app.toolbars.buttons["格式"], panel = app.navigationBars["格式"]
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        XCTAssertFalse(button.exists, "Nobody writes yet")
        editor.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), app.debugDescription)
        app.typeText("手套")
        XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)
        button.tap()
        let list = app.descendants(matching: .any)["list.bullet"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
        list.tap()
        XCTAssertTrue(app.staticTexts["• 手套"].waitForExistence(timeout: 5), app.debugDescription)
        panel.buttons["關閉"].tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "Nobody writes any more")
        app.typeText("\n鞋子")
        XCTAssertTrue(app.staticTexts["• 手套\n• 鞋子"].waitForExistence(timeout: 5), app.debugDescription)
        button.tap()
        XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("open")
        // As when iOS opens the panel, other words can be selected, and no keyboard comes over it.
        place(CGVector(dx: 50, dy: 10), in: editor).doubleTap()
        let end = app.descendants(matching: .any)["com.apple.text.grabber.trailing"].firstMatch
        XCTAssertTrue(end.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("selected")
        XCTAssertFalse(button.exists)
        XCTAssertTrue(panel.exists)
        // Pulled down it closes too. The next tap in the text brings the keyboard back.
        let top = panel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 180)))
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5), app.debugDescription)
        print("FORMAT keyboard after a pull: \(button.exists)")
        editor.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)

        // Whoever ends writing while the panel is open is done with it too.
        try recorder.restart(scene: "RichText/editing")
        editor.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)
        button.tap()
        XCTAssertTrue(panel.waitForExistence(timeout: 5), app.debugDescription)
        app.navigationBars.buttons["完成"].firstMatch.tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(keyboard.waitForExistence(timeout: 2), "The keyboard comes back")
    }

    /// ⌘Z takes back a list from the panel like typed words, and ⇧⌘Z brings it again.
    func testListIsTakenBack() throws {
        let recorder = try show("RichText/empty", as: "taken-back"), app = recorder.app
        let editor = app.textViews["借用須知"], panel = app.navigationBars["格式"]
        begin(editor, in: app)
        app.typeText("手套")
        app.toolbars.buttons["格式"].tap()
        let list = app.descendants(matching: .any)["list.bullet"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
        list.tap()
        XCTAssertTrue(app.staticTexts["• 手套"].waitForExistence(timeout: 5), app.debugDescription)
        panel.buttons["關閉"].tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5), app.debugDescription)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["手套"].waitForExistence(timeout: 5), app.debugDescription)
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.staticTexts["• 手套"].waitForExistence(timeout: 5), app.debugDescription)
        app.typeKey("z", modifierFlags: .command)
        app.typeText("和鞋子")
        XCTAssertTrue(app.staticTexts["手套和鞋子"].waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("written")
    }

    /// A list that a typed marker has begun is a step of its own. ⌘Z brings the marker as it was written, and it stays
    /// one, whatever is typed behind it. Step by step the text gets empty, and ⇧⌘Z does everything again.
    func testTypedListIsTakenBack() throws {
        let recorder = try show("RichText/empty", as: "typed-back"), app = recorder.app
        let editor = app.textViews["借用須知"]
        // iOS has a space in an item without words.
        let text = { (editor.value as? String ?? "").trimmingCharacters(in: .whitespaces) }
        // Presses until the text says this, and not for ever.
        let press = { (keys: XCUIElement.KeyModifierFlags, words: String) in
            var said: [String] = []
            repeat {
                app.typeKey("z", modifierFlags: keys)
                self.pause(0.5)
                said.append(text())
            } while said.last != words && said.count < 8
            print("TYPED until '\(words)': \(said)")
            XCTAssertEqual(said.last, words, "\(said)")
        }
        let isStored = { (words: String) in
            XCTAssertTrue(app.staticTexts[words].waitForExistence(timeout: 5), "\(words)\n\(app.debugDescription)")
        }
        for marker in ["-", "1."] {
            if marker != "-" { try recorder.restart() }
            begin(editor, in: app)
            app.typeText(marker + " ")
            XCTAssertEqual(text(), "", "No list begins")
            press(.command, marker)
            press([.command, .shift], "")
            app.typeText("手套")
            isStored(marker + " 手套")
            XCTAssertEqual(text(), "手套", "The list is not there again")

            // A Return in front of the list leaves a space of iOS when it is taken back.
            if marker != "-" {
                app.typeKey(.leftArrow, modifierFlags: .command)
                app.typeText("\n")
                XCTAssertTrue(text().hasSuffix("\n手套"), text())
            }
            press(.command, marker)
            press(.command, "")
            press([.command, .shift], "手套")
            isStored(marker + " 手套")

            // What is typed next looks like what is there: first an item of the list, then words behind a marker.
            press(.command, "")
            app.typeText("鞋子")
            isStored(marker + " 鞋子")
            XCTAssertEqual(text(), "鞋子", "The item has left its list")
            press(.command, marker)
            app.typeText("手套")
            XCTAssertEqual(text(), marker + " 手套", "The marker is a list again")
            app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2))
            XCTAssertEqual(text(), marker, "The marker is a list again")
            press(.command, "")
            app.typeText("鞋子")
            isStored("鞋子")
        }
    }

    /// Whatever somebody does with a list is taken back until nothing is there, and done again until everything is. iOS
    /// stops the app when a step does not find the text as it left it.
    func testEveryListIsTakenBack() throws {
        let recorder = try show("RichText/empty", as: "every-list"), app = recorder.app
        let editor = app.textViews["借用須知"], end = (XCUIKeyboardKey.rightArrow, XCUIElement.KeyModifierFlags.command)
        let press = { (keys: [(XCUIKeyboardKey, XCUIElement.KeyModifierFlags)]) in
            for (key, modifier) in keys { app.typeKey(key, modifierFlags: modifier) }
        }
        let text = { editor.value as? String ?? "" }
        let state = { [text(), self.kept(in: app)] }
        // What is there on the way, and has to come back.
        var seen: [[String]] = []
        let note = { (stored: String) in
            self.pause(0.3)
            seen.append(state())
            XCTAssertEqual(seen.last?.last, stored)
        }
        let delete = { app.typeText(XCUIKeyboardKey.delete.rawValue) }
        // What iOS does by itself on the way is in each of them once.
        let cases: [(name: String, stored: String, write: () throws -> Void)] = [
            // Items lose their last word, the last one and one between others, and an item comes to the line before.
            ("emptied", "- 衣", {
                app.typeText("- 手\n鞋")
                delete()
                note("- 手\n- ")
                try self.seeMarker("without words", recorder)
                app.typeText("鞋")
                press([(.upArrow, []), (.leftArrow, .command), (.rightArrow, [])])
                delete()
                note("- \n- 鞋")
                app.typeText("帽\n")
                note("- 帽\n- \n- 鞋")
                app.typeText("子")
                note("- 帽\n- 子\n- 鞋")
                press([(.rightArrow, [])])
                delete()
                note("- 帽\n- 子鞋")
                self.selectAll(in: app)
                delete()
                note("- ")
                try self.seeMarker("without any words", recorder)
                app.typeText("衣")
            }),
            // Each line stays what it was: the last one, of which nothing is selected, and the one behind a line that is cut.
            // What is cut can be pasted, and words typed over an item are no item, also when they are typed again.
            ("cut", "1. 手套\n\n鞋雨衣子\n", {
                app.typeText("手套\n雨衣\n")
                self.selectAll(in: app)
                app.toolbars.buttons["格式"].tap()
                let list = app.descendants(matching: .any)["list.number"].firstMatch
                XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
                list.tap()
                app.navigationBars["格式"].buttons["關閉"].tap()
                XCTAssertTrue(app.navigationBars["格式"].waitForNonExistence(timeout: 5), app.debugDescription)
                note("1. 手套\n2. 雨衣\n")
                press([(.rightArrow, [])])
                app.typeText("\n鞋")
                press([(.upArrow, []), (.upArrow, []), (.leftArrow, .command), (.downArrow, .shift)])
                note("1. 手套\n2. 雨衣\n\n鞋")
                app.typeKey("x", modifierFlags: .command)
                note("1. 手套\n\n鞋")
                press([(.downArrow, []), end])
                app.typeKey("v", modifierFlags: .command)
                note("1. 手套\n\n鞋雨衣\n")
                app.typeText("- 帽")
                press([(.leftArrow, .shift), (.leftArrow, .shift)])
                app.typeText("子\n")
            }),
            // The last pasted line is only a marker, for the words behind it. Taken back, a typed marker is words.
            ("pasted", "- 手\n- \n- 手\n- 鞋", {
                app.typeText("- ")
                app.typeKey("z", modifierFlags: .command)
                app.typeText("手\n- ")
                app.typeKey("z", modifierFlags: .command)
                note("- 手\n- ")
                self.selectAll(in: app)
                app.typeKey("c", modifierFlags: .command)
                press([(.rightArrow, [])])
                app.typeText("\n鞋")
                press([(.leftArrow, .command)])
                app.typeKey("v", modifierFlags: .command)
            }),
        ]
        for (name, stored, write) in cases {
            if name != cases[0].name { try recorder.restart() }
            begin(editor, in: app)
            seen = []
            try write()
            XCTAssertTrue(app.staticTexts[stored].waitForExistence(timeout: 5), "\(name)\n\(app.debugDescription)")
            let last = state()
            // Says each step at once: nothing comes after one that stops the app.
            let step = { (keys: XCUIElement.KeyModifierFlags) -> [String] in
                app.typeKey("z", modifierFlags: keys)
                self.pause(0.3)
                let now = state()
                print("BACK \(name) \(keys == .command ? "back" : "again"): \(now)")
                return now
            }
            var back = [last], steps = 0
            while !text().isEmpty, steps < 25 {
                let now = step(.command)
                if now != back.last { back.append(now) }
                steps += 1
            }
            XCTAssertEqual(text(), "", name)
            XCTAssertEqual(seen.filter { !back.contains($0) }, [], "\(name): it does not come back")
            // Two more, because a new simulator may lose a key. Without anything to do again nothing happens.
            var said = (0..<steps + 2).map { _ in step([.command, .shift]) }
            XCTAssertEqual(said.last, last, name)
            while said.dropLast().last == last { said.removeLast() }
            XCTAssertTrue(zip(said, said.dropFirst()).allSatisfy { $0 != $1 }, "\(name) has an empty step: \(said)")
            XCTAssertEqual(said, back.dropLast().reversed(), "\(name): done again in another way")
        }
    }

    /// A list has its marker before there is a word behind it, however it begins, and the prompt is gone. At the end of a
    /// text iOS draws it only when something stands there.
    func testMarkerStandsThereBeforeTheFirstWord() throws {
        let recorder = try show("RichText/empty", as: "marker"), app = recorder.app
        let editor = app.textViews["借用須知"]
        let delete = { app.typeText(XCUIKeyboardKey.delete.rawValue) }
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        for (typed, stored) in [("- ", "- "), ("• ", "• "), ("* ", "• "), ("1. ", "1. "), ("手\n- ", "手\n- ")] {
            app.typeText(typed)
            XCTAssertTrue(app.staticTexts[stored].waitForExistence(timeout: 5), "\(typed)\n\(app.debugDescription)")
            try seeMarker(typed, recorder)
            // Delete ends the list, and nothing stays in the text.
            delete()
            if stored.hasPrefix("手") { delete() }
            XCTAssertTrue(app.staticTexts[stored].waitForNonExistence(timeout: 5), app.debugDescription)
            XCTAssertEqual(editor.value as? String, "")
        }
        app.toolbars.buttons["格式"].tap()
        for (button, stored) in [("list.bullet", "• "), ("list.dash", "- "), ("list.number", "1. ")] {
            let list = app.descendants(matching: .any)[button].firstMatch
            XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
            list.tap()
            XCTAssertTrue(app.staticTexts[stored].waitForExistence(timeout: 5), "\(button)\n\(app.debugDescription)")
            try seeMarker(button, recorder)
        }
        // The same button ends the list again.
        app.descendants(matching: .any)["list.number"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1. "].waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(editor.value as? String, "")
    }

    /// 「加入連結」 is in the menu of the selected text. A sheet asks for the address, and the text has the keyboard
    /// again afterwards. When nobody writes any more, a finger that stays on the same word brings a menu with
    /// 「編輯連結」.
    func testLinkIsAddedFromTheMenu() throws {
        let recorder = try show("RichText/writing", as: "add-link"), app = recorder.app
        let sheet = app.navigationBars["加入連結"], address = app.textFields["連結至"], name = app.textFields["名稱"]
        selectAWord(in: app)
        openInMenu("加入連結", of: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(sheet.buttons["完成"].isEnabled)
        let selected = name.value as? String ?? ""
        XCTAssertNotEqual(selected, "選填", "The selected word is not the name")
        app.typeText("example.com/tools")
        XCTAssertEqual(address.value as? String, "example.com/tools", "The address does not have the keyboard")
        sheet.buttons["完成"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), app.debugDescription)
        app.typeText("＊")
        let text = app.textViews["借用須知"].value as? String ?? ""
        XCTAssertTrue(text.contains(selected + "＊"), "The cursor is not behind the link: \(text)")
        app.navigationBars.buttons["完成"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("linked")
        // The third character of the line.
        let size = UIFont.preferredFont(forTextStyle: .body).pointSize
        let link = place(CGVector(dx: size * 2.5, dy: 10), in: app.textViews["借用須知"])
        XCTAssertTrue(hold(link, until: command("編輯連結", in: app), in: app), app.debugDescription)
        openInMenu("編輯連結", of: app)
        XCTAssertTrue(app.navigationBars["編輯連結"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(address.value as? String, "https://example.com/tools")
        XCTAssertEqual(name.value as? String, selected, "What is typed behind a link does not belong to it")
        try recorder.shoot("again")

        try recorder.restart()
        selectAWord(in: app)
        openInMenu("加入連結", of: app, before: { try? recorder.shoot("menu") })
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("sheet")
        // A colon alone is no start of an address.
        address.write("example.com:8080/Help:1")
        sheet.buttons["完成"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), app.debugDescription)
        app.navigationBars.buttons["完成"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(hold(link, until: command("編輯連結", in: app), in: app), app.debugDescription)
        openInMenu("編輯連結", of: app)
        XCTAssertTrue(app.navigationBars["編輯連結"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(address.value as? String, "https://example.com:8080/Help:1")
    }

    /// A finger that stays on a link gets the menu of iOS, as in a text that can only be read. Ours has 「編輯連結」
    /// and 「移除連結」 in it too.
    func testLinkUnderAFingerIsChanged() throws {
        let recorder = try show("RichText/reading", as: "link-menu"), app = recorder.app
        let ofIOS = first("label BEGINSWITH '拷貝'", in: app)
        for (scene, name) in [("RichText/reading", "交通方式"), ("RichText/editing", "常見問題")] {
            try recorder.restart(scene: scene)
            let link = app.links[name]
            XCTAssertTrue(link.waitForExistence(timeout: 20), app.debugDescription)
            // At its place, as a finger: XCTest asks what is under the element before it presses that.
            let middle = CGVector(dx: link.frame.midX, dy: link.frame.midY)
            let finger = app.window.coordinate(withNormalizedOffset: .zero).withOffset(middle)
            XCTAssertTrue(hold(finger, until: ofIOS, in: app), "\(scene)\n\(app.debugDescription)")
        }
        let ours = command("編輯連結", in: app), sharing = NSPredicate(format: "label BEGINSWITH '分享'")
        let last = app.buttons.matching(sharing).firstMatch
        XCTAssertGreaterThan(ours.frame.minY - last.frame.maxY, 4, "A group of its own: those of iOS have icons")
        ours.tap()
        let name = app.textFields["名稱"], editor = app.textViews["借用須知"]
        let changed = place(CGVector(dx: 20, dy: -10), in: editor, from: CGVector(dx: 0, dy: 1))
        XCTAssertTrue(name.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(app.textFields["連結至"].value as? String, "https://example.com/questions")
        name.write("＊")
        XCTAssertEqual(name.value as? String, "常見問題＊")
        app.navigationBars["編輯連結"].buttons["完成"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("changed")
        XCTAssertTrue((editor.value as? String ?? "").contains("常見問題＊在這裡"), "\(editor.value ?? "")")
        XCTAssertTrue(hold(changed, until: command("移除連結", in: app), in: app), app.debugDescription)
        try recorder.shoot("menu")
        command("移除連結", in: app).tap()
        try recorder.shoot("removed")
    }

    /// One tap starts to write where the finger was, and nothing moves: not while writing and not afterwards.
    func testTapInATextWritesThere() throws {
        let recorder = try show("RichText/editing", as: "place"), app = recorder.app
        let editor = app.textViews["借用須知"], below = app.staticTexts["負責人"], keyboard = app.keyboards.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        let text = editor.value as? String ?? "", places = [editor.frame, below.frame]
        XCTAssertFalse(keyboard.exists)
        // Behind the tenth character of the first line; one is as wide as the text is high.
        let size = UIFont.preferredFont(forTextStyle: .body).pointSize
        let finger = place(CGVector(dx: size * 10, dy: 10), in: editor)
        finger.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual([editor.frame, below.frame], places)
        app.typeText("＊")
        let written = editor.value as? String ?? ""
        let cursor = written.distance(from: written.startIndex, to: written.firstIndex(of: "＊") ?? written.endIndex)
        XCTAssertLessThanOrEqual(abs(cursor - 10), 2, "The cursor was at \(cursor)")
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertEqual(editor.value as? String, text)
        app.navigationBars.buttons["完成"].tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertEqual([editor.frame, below.frame], places)
        try recorder.shoot("done")
        finger.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("tapped")
    }

    /// A tap on a link opens it, also while somebody writes. Beside the link it starts to write.
    func testLinkOpensAndTextBesideItIsWritten() throws {
        let recorder = try show("RichText/editing", as: "link"), app = recorder.app
        let editor = app.textViews["借用須知"]
        XCTAssertTrue(editor.waitForExistence(timeout: 20), app.debugDescription)
        print("VoiceOver finds these links: \(editor.links.allElementsBoundByIndex.map(\.label))")
        // The last line begins with the link, which has four characters.
        let size = UIFont.preferredFont(forTextStyle: .body).pointSize, line = CGVector(dx: 0, dy: 1)
        let link = place(CGVector(dx: size * 2, dy: -10), in: editor, from: line)
        link.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), app.debugDescription)
        app.activate()
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        try recorder.shoot("back")
        place(CGVector(dx: size * 7, dy: -10), in: editor, from: line).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("beside")
        link.tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), app.debugDescription)
        // For a moment both are in front. The next test would not open the app anew, and behind Safari it shows nothing.
        XCTAssertTrue(becomesTrue(every: 0.5) { app.state != .runningForeground }, "The app is still in front")
    }

    /// A name is one paragraph: Return puts the keyboard away.
    func testReturnEndsAName() throws {
        let recorder = try show("RichText/editing", as: "name"), app = recorder.app
        let name = command("小組名稱", in: app)
        XCTAssertTrue(name.waitForExistence(timeout: 20))
        name.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("ended")
        XCTAssertEqual(name.value as? String, "器材小組")
    }

    /// A dash at the start of a line begins a list. Return goes on with it, and ends it on a line without words. The
    /// app gets the dashes, and nothing else.
    func testListsInOurEditor() throws {
        let recorder = try show("RichText/lists-swiftui", as: "list"), app = recorder.app
        // iOS puts a space into an item without words.
        let system = app.textViews["text"], keyboard = app.keyboards.firstMatch
        XCTAssertTrue(system.waitForExistence(timeout: 20))
        place(CGVector(dx: -20, dy: -10), in: system, from: CGVector(dx: 1, dy: 1)).tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), app.debugDescription)
        app.typeText("\n")
        XCTAssertTrue((system.value as? String ?? "").hasSuffix("木屑\n "), "\(system.value ?? "")")
        // Delete goes back to the line before, as in any text.
        app.typeText(XCUIKeyboardKey.delete.rawValue + "好")
        XCTAssertTrue((system.value as? String ?? "").hasSuffix("木屑好 "), "\(system.value ?? "")")

        try recorder.restart(scene: "RichText/empty")
        let editor = app.textViews["借用須知"]
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        editor.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), app.debugDescription)
        app.typeText("- 手套\n鞋子\n")
        XCTAssertTrue(app.staticTexts["- 手套\n- 鞋子\n- "].waitForExistence(timeout: 5), app.debugDescription)
        app.typeText("\n最後")
        XCTAssertEqual(editor.value as? String, "手套\n鞋子\n最後")
        XCTAssertTrue(app.staticTexts["- 手套\n- 鞋子\n最後"].waitForExistence(timeout: 5), app.debugDescription)
        try recorder.shoot("ended")

        // An item between two others leaves no space behind its words, and a number stays as it was written.
        try recorder.restart(scene: "RichText/empty")
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        editor.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), app.debugDescription)
        app.typeText("01. 手套\n- 鞋子\n雨衣")
        app.typeKey(.upArrow, modifierFlags: [])
        app.typeKey(.rightArrow, modifierFlags: .command)
        app.typeText("\n帽子")
        XCTAssertTrue(
            app.staticTexts["01. 手套\n- 鞋子\n- 帽子\n- 雨衣"].waitForExistence(timeout: 5), app.debugDescription
        )
    }

    /// A marker in front of copied words is pasted with them. At the start of a line it begins a list, as a typed one
    /// does, and no line comes in front of it. In the middle of a line it stays as it is written. An item of a list has
    /// its own.
    func testPastedLineKeepsItsNumber() throws {
        let recorder = try show("RichText/empty", as: "pasted"), app = recorder.app
        let editor = app.textViews["借用須知"]
        let isShown = { (words: String) in
            let shown = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", words)).firstMatch
            return shown.waitForExistence(timeout: 5)
        }
        let paste = { app.typeKey("v", modifierFlags: .command) }
        // iOS has a space in an item without words, and leaves it behind them.
        let text = { (editor.value as? String ?? "").trimmingCharacters(in: .whitespaces) }
        let copy = { (words: String, count: Int) in
            self.begin(editor, in: app)
            app.typeText(words)
            for _ in 0..<count { app.typeKey(.leftArrow, modifierFlags: .shift) }
            app.typeKey("c", modifierFlags: .command)
            app.typeKey(.rightArrow, modifierFlags: [])
        }
        // Two lines into the middle of one, and into a text without words. iOS may put a space between two words.
        copy("看3. 借用規則\n要簽名", 11)
        paste()
        XCTAssertTrue(isShown("看3\\. 借用規則\n要簽名 ?3\\. 借用規則\n要簽名"), app.debugDescription)
        selectAll(in: app)
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        paste()
        XCTAssertTrue(isShown("3\\. 借用規則\n要簽名"), app.debugDescription)
        app.typeText("好")
        XCTAssertEqual(text(), "借用規則\n要簽名好", "The cursor is not behind what was pasted")

        // A list of two items into the next item of another one, and into the line below it. Its numbers go on.
        try recorder.restart()
        copy("看3. 手套\n4. 鞋子", 8)
        let both = "看3\\. 手套\n4\\. 鞋子\n5\\. 手套\n6\\. 鞋子"
        for before in ["看3\\. 手套\n4\\. 鞋子\n5\\. ", "看3\\. 手套\n4\\. 鞋子\n"] {
            app.typeText("\n")
            XCTAssertTrue(isShown(before), app.debugDescription)
            paste()
            XCTAssertTrue(isShown(both), app.debugDescription)
            XCTAssertTrue(text().hasSuffix("鞋子\n手套\n鞋子"), text())
            // Taken back, nothing of it stays. The marker in front of it is a step too.
            app.typeKey("z", modifierFlags: .command)
            app.typeKey("z", modifierFlags: .command)
            XCTAssertTrue(isShown(before), app.debugDescription)
        }
    }

    /// The row grows with the text and the page scrolls, so that the line somebody writes stays above the keyboard, as
    /// in the note of Contacts.
    func testLongTextStaysAboveTheKeyboard() throws {
        let recorder = try show("RichText/long-prompt", as: "long"), app = recorder.app
        let keyboard = app.keyboards.firstMatch, lines = (1...25).map { "\n第\($0)行" }.joined()
        let isField = NSPredicate(
            format: "label == 'iOS' AND (elementType == %lu OR elementType == %lu)",
            XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue
        )
        let field = app.descendants(matching: .any).matching(isField).firstMatch
        let ofIOS = endOfText(in: field, above: app.staticTexts["借用須知"], of: app, with: lines)
        XCTAssertGreaterThan(ofIOS, keyboard.frame.minY, "The field of iOS follows its text now. Then ours can go")
        try recorder.shoot("ios")

        try recorder.restart(scene: "RichText/editing")
        let editor = app.textViews["借用須知"], next = app.staticTexts["負責人"]
        let bar = app.toolbars.buttons["格式"]
        let ours = endOfText(in: editor, above: next, of: app, with: lines)
        XCTAssertTrue(bar.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertLessThanOrEqual(ours, bar.frame.minY, "The line is behind the bar above the keyboard")
        try recorder.shoot("written")

        // A finger on a line that the keyboard is going to cover.
        if keyboard.exists { app.navigationBars.buttons["完成"].tap() }
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5), app.debugDescription)
        let tapped = endOfText(in: editor, above: next, of: app, with: nil)
        XCTAssertLessThanOrEqual(tapped, bar.frame.minY, "The keyboard covers the line")
        try recorder.shoot("tapped")

        // The field of iOS again, with `staysInSight()`.
        try recorder.restart(scene: "TextEditor/in-form")
        let about = command("說明", in: app), below = app.staticTexts["寫會做什麼、要帶什麼。"]
        let followed = endOfText(in: about, above: below, of: app, with: lines)
        XCTAssertLessThanOrEqual(followed, keyboard.frame.minY, "The line of a field of iOS is behind the keyboard")
        try recorder.shoot("field")
    }

    /// A page without a list has no rows that tell its fields apart. It stays where somebody writes, and does not go back to
    /// the name further up.
    func testPageStaysWhereSomebodyWrites() throws {
        let app = try show("TextEditor/two-fields", as: "written").app
        let about = app.textViews["說明"], below = app.staticTexts["寫會做什麼、要帶什麼。"]
        // So many that the name is far above the last one.
        let lines = (1...25).map { "\n第\($0)行" }.joined()
        let end = endOfText(in: about, above: below, of: app, with: lines)
        XCTAssertLessThanOrEqual(end, app.toolbars.buttons["格式"].frame.minY, "The keyboard covers the line")
        let place = below.frame.minY
        pause(1)
        XCTAssertEqual(below.frame.minY, place, accuracy: 1, "The page goes to another field")
    }

    /// Where the last line ends on the screen after somebody has tapped behind it and written.
    private func endOfText(
        in field: XCUIElement, above next: XCUIElement, of app: XCUIApplication, with words: String?
    ) -> CGFloat {
        XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
        // The frame of a text ends at the keyboard, even when the text goes on behind it. The next row keeps its own.
        let distance = next.frame.minY - field.frame.maxY
        place(CGVector(dx: -20, dy: -10), in: field, from: CGVector(dx: 1, dy: 1)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        if let words { app.typeText(words) }
        let end = next.waitForExistence(timeout: 2) ? next.frame.minY - distance : .infinity
        print("LONG \(field): ends at \(end)")
        return end
    }

    /// The first tap on a token of the search field selects it. The delete key takes it out.
    func testTapOnASearchTokenSelectsIt() throws {
        let recorder = try show("Search/tokens", as: "token"), app = recorder.app
        let token = app.searchFields.firstMatch.otherElements["攝影棚"].firstMatch
        XCTAssertTrue(token.waitForExistence(timeout: 20), app.debugDescription)
        token.tap()
        try recorder.shoot("selected")
        XCTAssertTrue(token.exists)
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(token.waitForNonExistence(timeout: 5), app.debugDescription)
    }

    private func show(_ scene: String, as id: String) throws -> ScreenRecorder {
        let page = scene.lowercased().replacing("/", with: "-")
        try skipUnlessWanted(page, in: String(scene.prefix { $0 != "/" }))
        return try ScreenRecorder("\(page)-\(id)", scene: scene)
    }

    private func place(
        _ offset: CGVector, in element: XCUIElement, from corner: CGVector = .zero
    ) -> XCUICoordinate {
        element.coordinate(withNormalizedOffset: corner).withOffset(offset)
    }

    /// Presses on a link until its menu is there. In the simulator iOS now and then drops the menu at once and opens the
    /// link when the finger goes up, in a text view without anything of ours too.
    private func hold(_ finger: XCUICoordinate, until wanted: XCUIElement, in app: XCUIApplication) -> Bool {
        for time in 1...5 {
            finger.press(forDuration: 1.5)
            let hasMenu = wanted.waitForExistence(timeout: 5)
            print("LINK press \(time): menu \(hasMenu), the app is still there: \(app.state == .runningForeground)")
            if hasMenu { return true }
            app.activate()
            guard app.wait(for: .runningForeground, timeout: 20) else { return false }
        }
        return false
    }

    private func command(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    private func first(_ format: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: format)).firstMatch
    }

    /// Trial, not for the work branch: every step of a drag, in our text and in the text view of iOS. In another trial the
    /// first line of our text never came down, 12 times out of 12, and the one of iOS always did.
    func testTrialDragSteps() throws {
        try skipUnlessWanted("richtext-trial-drag", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("richtext-trial-drag", scene: "RichText/empty"), app = recorder.app
        let short = "請先準備\n- 圍裙\n包住腳趾的鞋子", long = "請先準備這些東西\n- 圍裙\n包住腳趾的鞋子"
        let down = CGVector(dx: 200, dy: 58), ofIOS = CGVector(dx: 200, dy: 66)
        // Without a text it is the one of iOS, where the words begin at (5, 8). A character is 17 points wide.
        let cases: [(name: String, text: String?, from: CGVector, to: CGVector)] = [
            ("as it was", short, CGVector(dx: 39, dy: 11), down),
            ("as it was, silent", short, CGVector(dx: 39, dy: 11), down),
            ("the middle of the words", short, CGVector(dx: 34, dy: 11), down),
            ("a longer line, its middle", long, CGVector(dx: 68, dy: 11), down),
            ("a longer line, 29 from its end", long, CGVector(dx: 107, dy: 11), down),
            ("no list", "請先準備\n圍裙\n包住腳趾的鞋子", CGVector(dx: 39, dy: 11), down),
            ("less far to the right", short, CGVector(dx: 39, dy: 11), CGVector(dx: 120, dy: 58)),
            ("the last line up", short, CGVector(dx: 90, dy: 55), CGVector(dx: 200, dy: 36)),
            ("the first of seven lines", "手套和圍巾\n雨衣\n鞋子\n帽子\n- 圍巾\n外套\n口罩", CGVector(dx: 42, dy: 11), CGVector(dx: 150, dy: 102)),
            ("iOS, as it was", nil, CGVector(dx: 39, dy: 19), ofIOS),
            ("iOS, 29 from the end", nil, CGVector(dx: 44, dy: 19), ofIOS)
        ]
        var dropped: [String: [Bool]] = [:]
        for round in 1...2 {
            for (number, (name, words, from, to)) in cases.enumerated() {
                print("TRIAL === \(name), \(round)")
                try? FileManager.default.removeItem(atPath: "/tmp/drag-trial.log")
                try name.write(toFile: "/tmp/drag-trial-flags", atomically: true, encoding: .utf8)
                try recorder.restart(scene: words == nil ? "RichText/lists-swiftui" : "RichText/empty")
                let text = app.textViews[words == nil ? "text" : "借用須知"]
                begin(text, in: app)
                app.typeKey(.downArrow, modifierFlags: .command)
                app.typeText(words ?? "好")
                pause(1)
                let isUp = name.contains("up")
                app.typeKey(isUp ? .downArrow : .upArrow, modifierFlags: .command)
                app.typeKey(isUp ? .leftArrow : .rightArrow, modifierFlags: [.command, .shift])
                pause(1)
                let before = text.value as? String
                print("TRIAL \(before.debugDescription) in \(text.frame), keyboard \(app.keyboards.firstMatch.frame)")
                sayTrial("selected")
                place(from, in: text).press(
                    forDuration: 1.2, thenDragTo: place(to, in: text), withVelocity: .slow, thenHoldForDuration: 1
                )
                pause(1)
                let isDropped = text.value as? String != before
                dropped[name, default: []].append(isDropped)
                sayTrial("dropped \(isDropped), \((text.value as? String).debugDescription), keyboard \(app.keyboards.firstMatch.exists)")
                guard !isDropped else { continue }
                let menu = first("label IN {'剪下', '拷貝', '貼上'}", in: app)
                print("TRIAL a menu is open: \(menu.exists)")
                // The picture takes the keyboard away.
                guard round == 2 else {
                    try recorder.shoot("case-\(number)")
                    continue
                }
                place(CGVector(dx: 60, dy: 40), in: text).tap()
                pause(1)
                sayTrial("tapped in the second line")
            }
        }
        for name in cases.map(\.name) { print("TRIAL dropped, \(name): \(dropped[name] ?? [])") }
    }

    /// Trial, not for the work branch: what the keyboard of iOS tells a text while somebody composes letters, chooses a
    /// character and takes it back, in the text view of iOS alone and in ours. A text view that was only told to do it
    /// stopped the app when it was taken back twice, also the one of iOS alone.
    func testTrialComposing() throws {
        try skipUnlessWanted("richtext-trial-composing", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("richtext-trial-composing", scene: "RichText/empty"), app = recorder.app
        try "composing".write(toFile: "/tmp/richtext-way", atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(atPath: "/tmp/richtext-way") }
        // Once a key of a keyboard comes that is plugged in, the one of iOS has Latin letters. So only fingers write.
        let tap = { (key: String) in
            let key = app.keys[key].firstMatch
            guard key.waitForExistence(timeout: 3) else { return print("TRIAL no key \(key)\n\(app.keyboards.firstMatch.debugDescription)") }
            key.tap()
        }
        let choose = {
            self.pause(1)
            let word = app.descendants(matching: .any).matching(NSPredicate(format: "label == '你'")).firstMatch
            guard !word.exists else { return word.tap() }
            print("TRIAL no candidate\n\(app.keyboards.firstMatch.debugDescription)")
        }
        let delete = { tap("delete") }, enter = { app.keyboards.buttons["Return"].firstMatch.tap() }
        let composed: [(String, () -> Void)] = [("ㄋ", { tap("ㄋ") }), ("ㄧ", { tap("ㄧ") }), ("ˇ", { tap("三聲、") })]
        let ways: [(String, [(String, () -> Void)])] = [
            ("chosen", composed + [("choose", choose)]),
            ("two characters", composed + [("choose", choose)] + composed + [("choose again", choose)]),
            ("taken back while composing", composed),
            ("deleted while composing", composed + [("delete", delete), ("delete", delete), ("delete", delete)]),
            ("Return while composing", composed + [("Return", enter)]),
            ("chosen and deleted", composed + [("choose", choose), ("delete", delete)]),
        ]
        // The second line of each, when there is one.
        let places: [(String, String, CGVector)] = [
            ("ios", "RichText/lists-swiftui", CGVector(dx: 60, dy: 41)), ("ours", "RichText/empty", CGVector(dx: 60, dy: 11)),
            ("ours, an item", "RichText/editing", CGVector(dx: 100, dy: 55)),
        ]
        for (who, scene, place) in places {
            for (way, acts) in ways {
                try? FileManager.default.removeItem(atPath: "/tmp/richtext-trial.log")
                try recorder.restart(scene: scene)
                let text = app.textViews[who == "ios" ? "text" : "借用須知"]
                XCTAssertTrue(text.waitForExistence(timeout: 20), app.debugDescription)
                self.place(place, in: text).tap()
                print("TRIAL === \(who), \(way): keyboard \(app.keyboards.firstMatch.waitForExistence(timeout: 10))")
                pause(1)
                let back = (1...4).map { ("back \($0)", { app.typeKey("z", modifierFlags: .command) }) }
                let again = (1...4).map { ("again \($0)", { app.typeKey("z", modifierFlags: [.command, .shift]) }) }
                for (name, act) in [("start", {})] + acts + back + again where app.state == .runningForeground {
                    act()
                    pause(0.5)
                    let isThere = app.state == .runningForeground
                    sayTrial(
                        "\(name): \(isThere ? (text.value as? String ?? "").debugDescription : "the app is gone")",
                        of: "/tmp/richtext-trial.log"
                    )
                }
                XCTAssertEqual(app.state, .runningForeground, "\(who) stops: \(way)")
            }
        }
    }

    private func sayTrial(_ what: String, of file: String = "/tmp/drag-trial.log") {
        for line in ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(separator: "\n") { print("TRIAL   \(line)") }
        try? FileManager.default.removeItem(atPath: file)
        print("TRIAL \(what)")
    }

    /// Lines that somebody drags to another place in the text go there with their markers, the app gets them, and one step
    /// takes them back. iOS tells nobody, and forgets all steps.
    func testDraggedLinesAreTakenBack() throws {
        let app = try show("RichText/empty", as: "dragged").app
        let editor = app.textViews["借用須知"]
        begin(editor, in: app)
        app.typeText("手套\n雨衣\n鞋子\n帽子\n- 圍巾\n外套\n口罩")
        // Away from both ends of what is selected. What is dragged comes about a line above the finger.
        let from = place(CGVector(dx: 110, dy: 112), in: editor), to = place(CGVector(dx: 150, dy: 50), in: editor)
        let after = drag(from, to: to, in: app, before: "手套\n雨衣\n鞋子\n帽子\n- 圍巾\n- 外套\n- 口罩") {
            app.typeKey(.upArrow, modifierFlags: .command)
            for _ in 0..<4 { app.typeKey(.downArrow, modifierFlags: []) }
            for _ in 0..<2 { app.typeKey(.downArrow, modifierFlags: .shift) }
        }
        XCTAssertTrue(after.contains("圍巾\n- 外套\n"), after)
    }

    /// Words that are dropped behind the last item stand right behind its words: the space for its marker is not one of
    /// them. Only large text has a last line that is high enough for a finger.
    func testDraggedWordsComeBehindTheLastItem() throws {
        let recorder = try show("RichText/empty", as: "dragged-behind"), app = recorder.app
        let editor = app.textViews["借用須知"]
        try recorder.restart(.largest)
        begin(editor, in: app)
        app.typeText("- 長手套\n雨衣")
        let from = place(CGVector(dx: 110, dy: 32), in: editor)
        let to = place(CGVector(dx: -20, dy: -6), in: editor, from: CGVector(dx: 1, dy: 1))
        let after = drag(from, to: to, in: app, before: "- 長手套\n- 雨衣") {
            app.typeKey(.upArrow, modifierFlags: .command)
            app.typeKey(.rightArrow, modifierFlags: [.command, .shift])
        }
        XCTAssertEqual(after, "- \n- 雨衣長手套")
    }

    /// Drags what is selected, takes it back and does it again. What the app has then.
    private func drag(
        _ from: XCUICoordinate, to: XCUICoordinate, in app: XCUIApplication, before: String, select: () -> Void
    ) -> String {
        let editor = app.textViews["借用須知"]
        XCTAssertTrue(app.staticTexts[before].waitForExistence(timeout: 5), app.debugDescription)
        // The first drag after a start sometimes ends without a drop, and the same words are selected again. With a drop iOS
        // forgets every step: without one the words that were typed last still go and come back.
        for attempt in 1...3 where kept(in: app) == before {
            editor.startWriting()
            if attempt > 1 {
                print("drag \(attempt) of \(before.debugDescription)")
                app.typeKey("z", modifierFlags: .command)
                pause(0.5)
                XCTAssertNotEqual(kept(in: app), before, "iOS dropped the words, and the app did not get them")
                app.typeKey("z", modifierFlags: [.command, .shift])
                pause(0.5)
                XCTAssertEqual(kept(in: app), before)
            }
            select()
            pause(1)
            from.press(forDuration: 1.2, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 1)
            pause(1)
        }
        let after = kept(in: app)
        XCTAssertNotEqual(after, before, "Nothing was dragged")
        // The keyboard may be gone by then, and without it no key comes.
        XCTAssertTrue(editor.startWriting(), app.debugDescription)
        let steps: [(XCUIElement.KeyModifierFlags, String)] = [(.command, before), ([.command, .shift], after)]
        for (keys, stored) in steps {
            app.typeKey("z", modifierFlags: keys)
            pause(0.5)
            XCTAssertEqual(kept(in: app), stored)
        }
        return after
    }

    /// What the app has. The page shows it below the text. The words that the keyboard suggests are in another window.
    private func kept(in app: XCUIApplication) -> String {
        let others = ["", "RichText", "借用須知", "會出現在預約的頁面。", "存起來的文字"] as NSArray
        let words = app.window.staticTexts.matching(NSPredicate(format: "NOT (label IN %@)", others)).firstMatch
        return words.exists ? words.label : ""
    }

    /// The last line has a marker, and behind it the cursor at most.
    private func seeMarker(_ name: String, _ recorder: ScreenRecorder) throws {
        let text = recorder.app.textViews["借用須知"].frame
        let line = CGRect(x: text.minX, y: text.maxY - 22, width: text.width, height: 22)
        let drawn = try Picture(recorder).pieces(in: line).map(\.maxX)
        print("MARKER \(name): \(drawn.map { $0 - line.minX })")
        XCTAssertTrue(drawn.contains { $0 < line.minX + 30 }, "\(name) has no marker: \(drawn)")
        XCTAssertTrue(drawn.allSatisfy { $0 < line.minX + 45 }, "Something else is there, \(name): \(drawn)")
    }

    /// Begins to write where no words are yet. After a start the app may lose its first key with ⌘, but it has lost none
    /// that came after an arrow. Here this one goes nowhere.
    private func begin(_ editor: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        // A keyboard alone may still be the one of the page before.
        XCTAssertTrue(editor.startWriting(), app.debugDescription)
        app.typeKey(.rightArrow, modifierFlags: [])
    }

    /// Everything is selected once it has ends to pull. A key that got lost comes again. The ends of what was selected
    /// before can still be there, so the first key comes in any case.
    private func selectAll(in app: XCUIApplication) {
        let end = app.descendants(matching: .any)["com.apple.text.grabber.trailing"].firstMatch
        for _ in 0..<2 {
            app.typeKey("a", modifierFlags: .command)
            if end.waitForExistence(timeout: 2) { return }
        }
    }

    /// The first word of the rules.
    private func selectAWord(in app: XCUIApplication) {
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        place(CGVector(dx: 30, dy: 10), in: app.textViews["借用須知"]).doubleTap()
    }

    /// The menu of a text shows a few commands and an arrow to the others. The bar above the keyboard has a
    /// 「格式」 too.
    private func openInMenu(_ name: String, of app: XCUIApplication, before: () -> Void = {}) {
        let isNamed = NSPredicate(format: "label == %@", name)
        let bar = app.toolbars.buttons.matching(isNamed).allElementsBoundByIndex.map(\.frame)
        let named = app.descendants(matching: .any).matching(isNamed)
        let inMenu = {
            named.allElementsBoundByIndex.filter { one in !bar.contains { $0.contains(one.frame) } }
        }
        var wanted = inMenu().first(where: \.isHittable)
        for _ in 0..<5 where wanted == nil {
            let arrow = first("label IN {'下一頁', '前進', '向前', '顯示更多項目'}", in: app)
            guard arrow.waitForExistence(timeout: 5) else { break }
            arrow.tap()
            pause(1)
            wanted = inMenu().first(where: \.isHittable)
        }
        // A command further down in the menu comes up for the finger.
        guard let wanted = wanted ?? inMenu().first else { return XCTFail("\(name)\n\(app.debugDescription)") }
        before()
        wanted.tap()
    }
}
