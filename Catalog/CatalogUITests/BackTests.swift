import SpecRecorderTesting
import XCTest

/// Says what is in the text after each step that is taken back.
@MainActor
final class BackTests: XCTestCase {
    func testA() throws { try walk("a", ["- 手套\n\n1. 雨衣"], returnAfterFirst: true) }
    func testB() throws { try walk("b", ["- ", "手套", "\n", "\n", "1. ", "雨衣"], returnAfterFirst: true) }
    func testC() throws { try walk("c", ["- 手套\n\n1. 雨衣"], returnAfterFirst: false) }
    func testD() throws { try walk("d", ["- ", "手套", "\n", "\n"], returnAfterFirst: false) }
    func testE() throws { try walk("e", ["- 手套\n鞋子"], returnAfterFirst: true) }
    func testF() throws { try walk("f", ["- 手套\n\n鞋子"], returnAfterFirst: true) }

    func testG() throws {
        let (app, editor) = try open("g")
        app.typeText("手套")
        app.toolbars.buttons["格式"].tap()
        let list = app.descendants(matching: .any)["list.bullet"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        list.tap()
        say("g", "list", app, editor)
        app.navigationBars["格式"].buttons["關閉"].tap()
        XCTAssertTrue(app.navigationBars["格式"].waitForNonExistence(timeout: 5))
        for _ in 0..<4 { back("g", app, editor) }
        for _ in 0..<4 { back("g", app, editor, again: true) }
    }

    private func walk(_ name: String, _ typed: [String], returnAfterFirst: Bool) throws {
        let (app, editor) = try open(name)
        for piece in typed {
            app.typeText(piece)
            say(name, "typed \(piece.debugDescription)", app, editor)
        }
        if returnAfterFirst {
            let lines = typed.joined().split(separator: "\n", omittingEmptySubsequences: true).count
            for _ in 1..<lines { app.typeKey(.upArrow, modifierFlags: []) }
            app.typeKey(.rightArrow, modifierFlags: .command)
            app.typeText("\n")
            say(name, "return", app, editor)
        }
        for _ in 0..<9 where editor.value as? String != "" { back(name, app, editor) }
        for _ in 0..<9 { back(name, app, editor, again: true) }
    }

    private func open(_ name: String) throws -> (XCUIApplication, XCUIElement) {
        try skipUnlessWanted("richtext-empty", in: "RichText")
        let app = try ScreenRecorder("richtext-empty-back-\(name)", scene: "RichText/empty").app
        let editor = app.textViews["借用須知"]
        XCTAssertTrue(editor.waitForExistence(timeout: 20))
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        return (app, editor)
    }

    private func back(_ name: String, _ app: XCUIApplication, _ editor: XCUIElement, again: Bool = false) {
        app.typeKey("z", modifierFlags: again ? [.command, .shift] : .command)
        say(name, again ? "again" : "back", app, editor)
    }

    private func say(_ name: String, _ step: String, _ app: XCUIApplication, _ editor: XCUIElement) {
        pause(0.7)
        let stored = app.staticTexts.allElementsBoundByIndex.map(\.label).last ?? ""
        print("BACK \(name) \(step): \((editor.value as? String ?? "").debugDescription) stored \(stored.debugDescription)")
    }
}
