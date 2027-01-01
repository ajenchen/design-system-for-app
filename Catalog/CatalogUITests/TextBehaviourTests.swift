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
        let field = app.textFields.firstMatch, buttons = app.steppers.firstMatch.buttons.firstMatch.frame
        XCTAssertEqual([field.label, field.value as? String], ["傳單", "120張"])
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
        let editor = app.textViews["借用須知"]
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("手套")
        place(CGVector(dx: 10, dy: 10), in: editor).doubleTap()
        openInMenu("格式", of: app)
        try recorder.shoot("menu")
        let more = first("label BEGINSWITH '更多' OR label BEGINSWITH '顯示更多'", in: app)
        XCTAssertTrue(more.waitForExistence(timeout: 5), app.debugDescription)
        more.tap()
        XCTAssertTrue(app.navigationBars["格式"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.toolbars.buttons["格式"].exists, "The bar stays above the panel")
        try recorder.shoot("open")
        print("PANEL \(app.debugDescription)")
        let list = first("label CONTAINS '列表' OR label CONTAINS '清單' OR label CONTAINS '項目符號'", in: app)
        XCTAssertTrue(list.waitForExistence(timeout: 5), "The panel has no lists")
        list.tap()
        try recorder.shoot("listed")
        app.descendants(matching: .any)["list.number"].firstMatch.tap()
        try recorder.shoot("numbered")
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
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        app.typeText("手套")
        app.toolbars.buttons["格式"].tap()
        let list = app.descendants(matching: .any)["list.bullet"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
        list.tap()
        XCTAssertTrue(app.staticTexts["• 手套"].waitForExistence(timeout: 5), app.debugDescription)
        panel.buttons["關閉"].tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5), app.debugDescription)
        // A new simulator may lose the first key with ⌘. Further below one has to do.
        let words = app.staticTexts["手套"]
        for _ in 0..<2 where !words.exists {
            app.typeKey("z", modifierFlags: .command)
            _ = words.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(words.exists, app.debugDescription)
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
            XCTAssertTrue(editor.waitForExistence(timeout: 20))
            editor.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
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
        // What the app has. The page shows it below the text.
        let others = ["", "RichText", "借用須知", "會出現在預約的頁面。", "存起來的文字"] as NSArray
        let kept = app.staticTexts.matching(NSPredicate(format: "NOT (label IN %@)", others)).firstMatch
        let text = { editor.value as? String ?? "" }
        let state = { [text(), kept.exists ? kept.label : ""] }
        // What is there on the way, and has to come back.
        var seen: [[String]] = []
        let note = { (stored: String) in
            self.pause(0.5)
            seen.append(state())
            XCTAssertEqual(seen.last?.last, stored)
        }
        let delete = { app.typeText(XCUIKeyboardKey.delete.rawValue) }
        // Then no words any more, and Delete once more.
        let empty = { (lines: String, states: [String]) in
            app.typeText(lines)
            press([(.upArrow, []), (.leftArrow, .command), (.rightArrow, [])])
            for stored in states {
                note(stored)
                delete()
            }
        }
        let cases: [(name: String, stored: String, write: () -> Void)] = [
            ("between", "- 手套\n- \n1. 雨衣", {
                app.typeText("- 手套\n\n1. 雨衣")
                press([(.upArrow, []), end])
                app.typeText("\n")
            }),
            ("before", "1. 手\n2. \n3. 套和鞋子", {
                app.typeText("1. 手套")
                press([(.leftArrow, [])])
                app.typeText("\n")
                press([(.leftArrow, []), end])
                app.typeText("\n")
                press([(.downArrow, []), end])
                app.typeText("和鞋子")
            }),
            ("deleted", "- 手套和鞋子", {
                app.typeText("- 手套\n" + XCUIKeyboardKey.delete.rawValue + "和鞋子")
            }),
            // The first one of the text ends its list. Any other goes back to the line before.
            ("first", "\n- 鞋子", { empty("- 手\n鞋子", ["- 手\n- 鞋子", "- \n- 鞋子"]) }),
            ("below", "雨衣\n- 鞋子", { empty("雨衣\n- 手\n鞋子", ["雨衣\n- 手\n- 鞋子", "雨衣\n- \n- 鞋子"]) }),
            // The last item keeps its marker without words, also when everything is selected.
            ("emptied", "- 帽子", {
                app.typeText("- 手套\n鞋")
                press([(.leftArrow, []), (.rightArrow, []), (.rightArrow, [])])
                delete()
                note("- 手套\n- ")
                app.typeText("雨衣")
                app.typeKey("a", modifierFlags: .command)
                delete()
                note("- ")
                app.typeText("帽子")
            }),
            // Words come to the line before too, and what is there has another list or none. By Delete, by a paste and by
            // Cut.
            ("joined", "雨衣手套手套", {
                app.typeText("雨衣\n- 手套")
                press([(.leftArrow, [.command, .shift])])
                app.typeKey("c", modifierFlags: .command)
                press([(.leftArrow, [])])
                note("雨衣\n- 手套")
                app.typeText(XCUIKeyboardKey.delete.rawValue + "\n- ")
                press([(.leftArrow, .shift)])
                note("雨衣\n- 手套")
                app.typeKey("v", modifierFlags: .command)
                XCTAssertTrue(app.staticTexts["雨衣手套手套"].waitForExistence(timeout: 5), app.debugDescription)
                app.typeText("\n- ")
                press([(.leftArrow, .shift)])
                note("雨衣手套\n- 手套")
                app.typeKey("x", modifierFlags: .command)
            }),
            // By a word that is typed instead, and from the line above.
            ("over", "雨衣和的鞋套", {
                app.typeText("雨衣\n- 手套")
                press([(.leftArrow, .command), (.rightArrow, [])])
                delete()
                press([(.leftArrow, .shift)])
                note("雨衣\n- 套")
                app.typeText("和\n- ")
                press([(.leftArrow, [])])
                app.typeText("的")
                note("雨衣和的\n- 套")
                press([(.rightArrow, .shift)])
                delete()
                app.typeText("鞋")
            }),
            ("beneath", "- 手套雨衣", {
                app.typeText("- 手套\n\n")
                note("- 手套\n")
                app.typeText(XCUIKeyboardKey.delete.rawValue + "\n\n雨衣")
                press([(.leftArrow, .command)])
                note("- 手套\n雨衣")
                delete()
            }),
            // A part of two lines comes back at another place. The list of the first one has ended before.
            ("moved", "雨套衣\n- 手", {
                app.typeText("- 雨衣\n手套")
                press([(.upArrow, []), (.leftArrow, .command)])
                delete()
                note("雨衣\n- 手套")
                press([(.downArrow, []), (.rightArrow, [])])
                press(Array(repeating: (.leftArrow, .shift), count: 3))
                app.typeKey("x", modifierFlags: .command)
                note("雨套")
                press([end])
                app.typeKey("v", modifierFlags: .command)
            }),
            // Nobody sees a marker in the line below a list. Two lists that come together count as one.
            ("together", "1. 手套\n2. 鞋子", {
                app.typeText("1. 手套\n\n")
                press([(.upArrow, []), (.downArrow, [])])
                app.typeText("雨衣")
                note("1. 手套\n雨衣")
                app.typeText("\n1. 鞋子")
                press([(.upArrow, []), (.leftArrow, .command), (.downArrow, .shift)])
                note("1. 手套\n雨衣\n1. 鞋子")
                delete()
            }),
            ("pasted", "- 手套\n- 手套\n- 鞋子", {
                app.typeText("- 手套")
                press([(.leftArrow, .shift), (.leftArrow, .shift)])
                app.typeKey("c", modifierFlags: .command)
                press([(.rightArrow, [])])
                app.typeText("\n")
                app.typeKey("v", modifierFlags: .command)
                XCTAssertTrue(app.staticTexts["- 手套\n- 手套"].waitForExistence(timeout: 5), app.debugDescription)
                app.typeText("\n鞋子")
            }),
            ("panel", "• 手套和鞋子", {
                app.typeText("手套")
                app.toolbars.buttons["格式"].tap()
                let list = app.descendants(matching: .any)["list.bullet"].firstMatch
                XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
                list.tap()
                app.navigationBars["格式"].buttons["關閉"].tap()
                XCTAssertTrue(app.navigationBars["格式"].waitForNonExistence(timeout: 5), app.debugDescription)
                app.typeText("和鞋子")
            }),
        ]
        for (name, stored, write) in cases {
            if name != cases[0].name { try recorder.restart() }
            XCTAssertTrue(editor.waitForExistence(timeout: 20))
            editor.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
            seen = []
            write()
            XCTAssertTrue(app.staticTexts[stored].waitForExistence(timeout: 5), "\(name)\n\(app.debugDescription)")
            let last = state()
            // Says each step at once: nothing comes after one that stops the app.
            let step = { (keys: XCUIElement.KeyModifierFlags) -> [String] in
                app.typeKey("z", modifierFlags: keys)
                self.pause(0.5)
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

    /// Trial: what iOS does with a list, alone and in our editor. Nothing is judged, everything is printed.
    func testTrialOfLists() throws {
        let recorder = try show("RichText/empty", as: "trial"), app = recorder.app
        let ours = app.textViews["借用須知"], system = app.textViews["text"]
        let others = ["", "RichText", "借用須知", "會出現在預約的頁面。", "存起來的文字", "換一份"] as NSArray
        let kept = app.staticTexts.matching(NSPredicate(format: "NOT (label IN %@)", others)).firstMatch
        let press = { (keys: [(XCUIKeyboardKey, XCUIElement.KeyModifierFlags)]) in
            for (key, modifier) in keys { app.typeKey(key, modifierFlags: modifier) }
        }
        let delete = { app.typeText(XCUIKeyboardKey.delete.rawValue) }
        // The text, and where something is drawn in each line: a marker is further left than words.
        let say = { (name: String, editor: XCUIElement) in
            self.pause(0.5)
            let isOurs = editor === ours, text = editor.frame
            var drawn: [[Int]] = []
            if let picture = try? Picture(recorder) {
                for top in stride(from: text.minY + (isOurs ? 0 : 8), to: text.maxY - 10, by: 22) {
                    let line = CGRect(x: text.minX, y: top, width: text.width, height: 22)
                    drawn.append(picture.pieces(in: line).map { Int($0.minX - text.minX) })
                }
            }
            let value = (editor.value as? String ?? "nothing").debugDescription
            print("TRIAL \(name): \(value) kept \(isOurs && kept.exists ? kept.label.debugDescription : "-") at \(drawn)")
        }
        let start = { (name: String, scene: String, words: String) in
            print("TRIAL --- \(name)")
            try? recorder.restart(scene: scene)
            let editor = scene == "RichText/empty" ? ours : system
            _ = editor.waitForExistence(timeout: 20)
            self.place(CGVector(dx: -20, dy: -10), in: editor, from: CGVector(dx: 1, dy: 1)).tap()
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 5)
            if !words.isEmpty { app.typeText(words) }
        }
        let back = { (name: String, editor: XCUIElement, count: Int) in
            for number in 1...count {
                app.typeKey("z", modifierFlags: .command)
                say("\(name) back \(number)", editor)
            }
            for number in 1...count {
                app.typeKey("z", modifierFlags: [.command, .shift])
                say("\(name) again \(number)", editor)
            }
        }
        // Presses on selected words until they come along, and lets them go somewhere else.
        let drag = { (editor: XCUIElement, from: CGVector, to: CGVector) in
            self.place(from, in: editor).press(
                forDuration: 1.5, thenDragTo: self.place(to, in: editor), withVelocity: .slow, thenHoldForDuration: 1
            )
        }
        let end = (XCUIKeyboardKey.rightArrow, XCUIElement.KeyModifierFlags.command)
        let lists = "RichText/lists-swiftui", empty = "RichText/empty"

        start("iOS: an item between two others, and the other Delete", lists, "")
        say("as it opens", system)
        press([(.upArrow, .command), (.downArrow, []), end])
        press([(.forwardDelete, [])])
        say("other Delete at the end of a line", system)
        app.typeText("\n")
        say("Return there", system)
        press([(.rightArrow, [])])
        delete()
        say("without the space", system)

        start("iOS: the last item without words", lists, "")
        press([(.upArrow, [.option, .shift])])
        delete()
        say("its words are deleted", system)
        app.typeText("雨")
        say("a word", system)
        back("last item", system, 2)

        start("iOS: everything deleted, first a list", lists, "")
        press([(.upArrow, .command), (.downArrow, .shift)])
        delete()
        say("the list comes first", system)
        app.typeKey("a", modifierFlags: .command)
        delete()
        say("everything deleted", system)
        app.typeText("雨")
        say("a word", system)

        start("iOS: Delete in front of the first item", lists, "")
        press([(.upArrow, .command), (.downArrow, .shift)])
        delete()
        press([(.upArrow, .command)])
        delete()
        say("Delete", system)
        back("first item", system, 1)

        start("iOS: drag", lists, "")
        press([(.upArrow, .command), (.downArrow, []), (.rightArrow, []), (.rightArrow, .shift), (.rightArrow, .shift),
               (.rightArrow, .shift)])
        say("selected", system)
        let inItem = CGVector(dx: 62, dy: 41)
        drag(system, inItem, CGVector(dx: 120, dy: 19))
        say("dropped", system)
        back("drag", system, 2)

        start("ours: an item between two others", empty, "- 手套\n鞋子")
        press([(.upArrow, []), end])
        app.typeText("\n")
        say("without words", ours)
        try recorder.shoot("between")

        start("ours: two lists come together", empty, "1. 手套\n\n雨衣\n1. 鞋子")
        press([(.upArrow, []), (.leftArrow, .command), (.downArrow, .shift)])
        delete()
        say("together", ours)
        try recorder.shoot("together")

        start("ours: a finger behind the last item", empty, "- 手套")
        place(CGVector(dx: -20, dy: -10), in: ours, from: CGVector(dx: 1, dy: 1)).tap()
        app.typeText("好")
        say("a word", ours)
        press([(.rightArrow, []), (.rightArrow, []), (.leftArrow, .shift), (.rightArrow, .shift), (.rightArrow, .shift)])
        app.typeText("的")
        press([(.leftArrow, [])])
        press([(.forwardDelete, [])])
        say("the other Delete takes the last word", ours)
        press([(.forwardDelete, [])])
        say("the other Delete at the end", ours)

        start("ours: spaces in an item, and a Return in words below the list", empty, "- 手套\n  ")
        app.typeText("\n")
        app.typeText("雨衣")
        say("the list has ended", ours)
        app.typeText("\n帽")
        say("one more line", ours)
        back("spaces", ours, 6)

        start("ours: drag over two lines", empty, "雨衣\n- 手套\n\n鞋子")
        press([(.upArrow, .command), (.rightArrow, []), (.rightArrow, .shift), (.rightArrow, .shift), (.rightArrow, .shift)])
        say("selected", ours)
        drag(ours, CGVector(dx: 25, dy: 11), CGVector(dx: 60, dy: 55))
        say("dropped", ours)
        back("drag", ours, 4)

        start("ours: drag into the last item", empty, "雨衣帽子\n- 手套")
        press([(.upArrow, .command), (.rightArrow, .shift), (.rightArrow, .shift)])
        drag(ours, CGVector(dx: 20, dy: 11), CGVector(dx: 120, dy: 33))
        say("dropped", ours)
        back("drag", ours, 3)

        start("ours: another text of the app", empty, "- 手套\n鞋子")
        delete()
        app.buttons["換一份"].tap()
        say("another text", ours)
        back("another text", ours, 2)
        app.typeText("好")
        say("a word", ours)

        print("TRIAL --- ours: where the page ends when it opens with the keyboard")
        for look in [ScreenRecorder.Look.standard, .dark, .dark, .dark, .dark, .dark] {
            try recorder.restart(look, scene: "RichText/writing")
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 20)
            pause(3)
            print("TRIAL place \(look.rawValue): \(ours.frame.minY)")
        }

        print("TRIAL --- ours: in front of a link at the start")
        try recorder.restart(scene: "RichText/writing")
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 20)
        place(CGVector(dx: 8, dy: 10), in: ours).doubleTap()
        openInMenu("加入連結", of: app)
        _ = app.navigationBars["加入連結"].waitForExistence(timeout: 5)
        app.typeText("example.com")
        app.navigationBars["加入連結"].buttons["完成"].tap()
        _ = app.navigationBars["加入連結"].waitForNonExistence(timeout: 5)
        press([(.upArrow, .command)])
        app.typeText("＊")
        pause(1)
        print("TRIAL links: \(ours.links.allElementsBoundByIndex.map(\.label)) \((ours.value as? String ?? "").prefix(8))")
        try recorder.shoot("in-front-of-link")
    }

    /// A list has its marker before there is a word behind it, however it begins, and the prompt is gone. At the end of a
    /// text iOS draws it only when something stands there.
    func testMarkerStandsThereBeforeTheFirstWord() throws {
        let recorder = try show("RichText/empty", as: "marker"), app = recorder.app
        let editor = app.textViews["借用須知"]
        let write = {
            XCTAssertTrue(editor.waitForExistence(timeout: 20))
            editor.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        }
        let check = { (name: String, stored: String) in
            XCTAssertTrue(app.staticTexts[stored].waitForExistence(timeout: 5), "\(name)\n\(app.debugDescription)")
            let text = editor.frame
            let line = CGRect(x: text.minX, y: text.maxY - 22, width: text.width, height: 22)
            // The marker, and behind it the cursor at most.
            let drawn = try Picture(recorder).pieces(in: line).map(\.maxX)
            print("MARKER \(name): \(drawn.map { $0 - line.minX })")
            XCTAssertTrue(drawn.contains { $0 < line.minX + 30 }, "\(name) has no marker: \(drawn)")
            XCTAssertTrue(drawn.allSatisfy { $0 < line.minX + 45 }, "Something else is there, \(name): \(drawn)")
            try recorder.shoot(name)
        }
        for (name, typed, stored) in [
            ("dash", "- ", "- "), ("dot", "• ", "• "), ("star", "* ", "• "), ("number", "1. ", "1. "),
            ("below", "手套\n- ", "手套\n- "),
        ] {
            if name != "dash" { try recorder.restart() }
            write()
            app.typeText(typed)
            try check(name, stored)
        }
        for (name, button, stored) in [
            ("panel-dot", "list.bullet", "• "), ("panel-dash", "list.dash", "- "), ("panel-number", "list.number", "1. "),
        ] {
            try recorder.restart()
            write()
            app.toolbars.buttons["格式"].tap()
            let list = app.descendants(matching: .any)[button].firstMatch
            XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
            list.tap()
            try check(name, stored)
        }
        // The same button ends the list again, and nothing stays in the text.
        app.descendants(matching: .any)["list.number"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1. "].waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(editor.value as? String, "")
        // So does Delete.
        try recorder.restart()
        write()
        app.typeText("- ")
        XCTAssertTrue(app.staticTexts["- "].waitForExistence(timeout: 5), app.debugDescription)
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(app.staticTexts["- "].waitForNonExistence(timeout: 5), app.debugDescription)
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
        // iOS may put a space between two words.
        let twice = "看3\\. 借用規則 ?3\\. 借用規則"
        let isShown = { (words: String) in
            let shown = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", words)).firstMatch
            return shown.waitForExistence(timeout: 5)
        }
        let write = {
            XCTAssertTrue(editor.waitForExistence(timeout: 20))
            editor.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        }
        let paste = { app.typeKey("v", modifierFlags: .command) }
        // iOS has a space in an item without words, and leaves it behind them.
        let text = { (editor.value as? String ?? "").trimmingCharacters(in: .whitespaces) }
        let copy = { (words: String, count: Int) in
            write()
            app.typeText(words)
            for _ in 0..<count { app.typeKey(.leftArrow, modifierFlags: .shift) }
            app.typeKey("c", modifierFlags: .command)
            app.typeKey(.rightArrow, modifierFlags: [])
        }
        copy("看3. 借用規則", 7)
        paste()
        XCTAssertTrue(isShown(twice), app.debugDescription)
        app.typeText("\n")
        paste()
        XCTAssertTrue(isShown(twice + "\n3\\. 借用規則"), app.debugDescription)
        XCTAssertTrue(text().hasSuffix("則\n借用規則"), text())
        app.typeText("\n")
        paste()
        XCTAssertTrue(isShown(twice + "\n3\\. 借用規則\n4\\. 借用規則"), app.debugDescription)
        try recorder.shoot("written")

        // Two lines into the middle of one, and into a text without words.
        try recorder.restart()
        copy("看3. 借用規則\n要簽名", 11)
        paste()
        let after = "看3\\. 借用規則\n要簽名 ?3\\. 借用規則\n要簽名"
        XCTAssertTrue(isShown(after), app.debugDescription)
        try recorder.shoot("lines")
        try recorder.restart()
        write()
        paste()
        XCTAssertTrue(isShown("3\\. 借用規則\n要簽名"), app.debugDescription)
        XCTAssertEqual(editor.value as? String, "借用規則\n要簽名")
        // Before the picture: nobody writes any more after the audit that comes with it.
        app.typeText("好")
        XCTAssertEqual(text(), "借用規則\n要簽名好", "The cursor is not behind what was pasted")
        try recorder.shoot("first")

        // A list of two items into the next item of another one, and into the line below it. Its numbers go on.
        let exactly = NSRegularExpression.escapedPattern(for:)
        for (name, markers) in [
            ("dashes", ["-", "-", "-", "-"]), ("dots", ["•", "•", "•", "•"]), ("numbers", ["3.", "4.", "5.", "6."]),
        ] {
            let list = "看\(markers[0]) 手套\n\(markers[1]) 鞋子"
            let both = exactly(list + "\n\(markers[2]) 手套\n\(markers[3]) 鞋子")
            for (place, returns, rest) in [("item", "\n", exactly("\n\(markers[2]) ")), ("line", "\n\n", "\\s*")] {
                try recorder.restart()
                // The second marker is a list already, and no words.
                copy(list, markers[0].count + 6)
                app.typeText(returns)
                paste()
                XCTAssertTrue(isShown(both), app.debugDescription)
                XCTAssertTrue(text().hasSuffix("鞋子\n手套\n鞋子"), text())
                // Taken back, nothing of it stays.
                let before = exactly(list) + rest
                for _ in 0..<2 where !isShown(before) { app.typeKey("z", modifierFlags: .command) }
                XCTAssertTrue(isShown(before), app.debugDescription)
                for _ in 0..<2 where !isShown(both) { app.typeKey("z", modifierFlags: [.command, .shift]) }
                XCTAssertTrue(isShown(both), app.debugDescription)
                try recorder.shoot("\(name)-\(place)")
            }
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
