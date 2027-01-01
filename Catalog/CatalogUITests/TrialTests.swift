import SpecRecorderTesting
import XCTest

/// Only a trial: it writes down what iOS does, in lines that begin with TRIAL.
@MainActor
final class TrialTests: XCTestCase {
    private func open(_ id: String) throws -> XCUIApplication {
        continueAfterFailure = true
        try skipUnlessWanted("textfield-\(id)", in: "TextField")
        return try ScreenRecorder("textfield-\(id)-test", scene: "TextField/\(id)").app
    }

    func testRows() throws {
        let app = try open("trial-rows")
        XCTAssertTrue(app.staticTexts["系統"].firstMatch.waitForExistence(timeout: 20))
        print("TRIAL ROWS \(app.collectionViews.firstMatch.debugDescription)")
        for name in ["手寫", "系統", "舊的", "新的"] {
            let field = app.textFields[name].firstMatch
            print("TRIAL FIELD \(name): \(field.exists), \(app.textFields.matching(identifier: name).count) of them")
            guard field.exists else { continue }
            for size in ["largest", "usual"] {
                let isReady = field.startWriting()
                app.typeText("1")
                app.buttons["換字級"].firstMatch.tap()
                pause(1.5)
                let hasKeyboard = field.value(forKey: "hasKeyboardFocus") as? Bool == true
                print("TRIAL SIZE \(name), to \(size): ready \(isReady), keyboard \(hasKeyboard) \(app.keyboards.firstMatch.exists), \(field.label)「\(field.value ?? "")」")
            }
        }
        print("TRIAL SECURE \(app.secureTextFields["密碼"].exists)")
    }

    func testMenus() throws {
        let app = try open("trial-menus")
        for menu in ["系統", "舊的", "新的"] {
            let button = app.buttons[menu].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
            button.tap()
            let choices = ["天文", "木工"].map {
                app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", menu + $0)).firstMatch
            }
            print("TRIAL MENU \(menu): opens \(choices[0].waitForExistence(timeout: 5))")
            choices[0].tap()
            pause(2)
            print("TRIAL MENU \(menu): open after the first choice: \(choices[1].exists), \(button.value ?? "")")
            if choices[1].exists {
                choices[1].tap()
                pause(1)
                print("TRIAL MENU \(menu): open after the second choice: \(choices[1].exists)")
                app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
                pause(1)
            }
            print("TRIAL MENU \(menu): \(button.debugDescription)")
        }
        let told = app.staticTexts["told"].firstMatch
        app.button(beginningWith: "種類").tap()
        let same = app.buttons["講座"].firstMatch
        XCTAssertTrue(same.waitForExistence(timeout: 5), app.debugDescription)
        same.tap()
        pause(1)
        print("TRIAL PICKER after the same choice: \(told.label)")
    }

    func testZhuyin() throws {
        let app = try open("trial-zhuyin"), log = app.staticTexts["log"].firstMatch
        for (name, send) in [("甲", "送出甲"), ("乙", "送出乙"), ("留言", "傳送")] {
            let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
            let field = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@ AND elementType IN %@", name, types)).firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
            field.startWriting()
            pause(1)
            if name == "甲" { print("TRIAL KEYS \(app.keys.allElementsBoundByIndex.map(\.label))") }
            // ㄋㄧˇ, and where the keys stand on an iPhone when they have other names.
            for (key, x, y) in [("ㄋ", 88.0, 697.0), ("ㄧ", 248, 654), ("ˇ", 93, 611)] { press(key, CGVector(dx: x, dy: y), in: app) }
            pause(1)
            say("\(name) written", field, log)
            app.buttons[send].firstMatch.tap()
            pause(2)
            say("\(name) sent", field, log)
            print("TRIAL ZHUYIN \(name): can send again \(app.buttons[send].firstMatch.exists)")
            press("ㄅ", CGVector(dx: 21, dy: 611), in: app)
            pause(1)
            say("\(name) goes on", field, log)
        }
    }

    private func press(_ key: String, _ place: CGVector, in app: XCUIApplication) {
        let named = app.keys[key].firstMatch
        if named.exists { return named.tap() }
        app.window.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
    }

    private func say(_ what: String, _ field: XCUIElement, _ log: XCUIElement) {
        print("TRIAL ZHUYIN \(what): 「\(field.value ?? "")」 \(log.exists ? log.label : "")")
    }
}
