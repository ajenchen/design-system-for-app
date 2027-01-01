import SpecRecorderTesting
import XCTest

/// Only a trial: it writes down what iOS does, in lines that begin with TRIAL.
@MainActor
final class TrialTests: XCTestCase {
    private func open(_ id: String) throws -> ScreenRecorder {
        continueAfterFailure = true
        try skipUnlessWanted("textfield-\(id)", in: "TextField")
        return try ScreenRecorder("textfield-\(id)-test", scene: "TextField/\(id)")
    }

    /// With the name above it, the middle of a field is between the two.
    private let below = CGVector(dx: 0.5, dy: 0.75)

    func testRows() throws {
        let app = try open("trial-rows").app
        XCTAssertTrue(app.staticTexts["系統"].firstMatch.waitForExistence(timeout: 20))
        for name in ["手寫", "系統", "舊的", "新的"] {
            let field = app.textFields[name].firstMatch
            for size in ["largest", "usual"] {
                let isReady = field.startWriting(at: below)
                if isReady { app.typeText("1") }
                app.buttons["換字級"].firstMatch.tap()
                pause(1.5)
                print("TRIAL SIZE \(name), to \(size): ready \(isReady), keyboard after it \(hasKeyboard(field)), \(field.label)「\(field.value ?? "")」 \(field.frame)")
            }
        }
        app.buttons["換字級"].firstMatch.tap()
        pause(1.5)
        for (name, other) in [("系統", "新的"), ("新的", "系統")] {
            app.textFields[other].firstMatch.startWriting(at: below)
            for (place, y) in [("name", 0.2), ("middle", 0.5)] {
                let field = app.textFields[name].firstMatch
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: y)).tap()
                pause(1.5)
                print("TRIAL TAP \(name), on its \(place) at the largest text: keyboard \(hasKeyboard(field))")
            }
        }
    }

    private func hasKeyboard(_ field: XCUIElement) -> Bool { field.value(forKey: "hasKeyboardFocus") as? Bool == true }

    func testMenus() throws {
        let recorder = try open("trial-menus"), app = recorder.app
        for menu in ["元件", "甲", "乙"] {
            let button = app.buttons[menu].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
            print("TRIAL MENU \(menu), off: \(button.frame)")
            button.tap()
            let choices = ["天文", "木工"].map {
                app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", menu + $0)).firstMatch
            }
            print("TRIAL MENU \(menu): opens \(choices[0].waitForExistence(timeout: 5))")
            guard choices[0].exists else { continue }
            choices[0].tap()
            pause(2)
            print("TRIAL MENU \(menu): open after the first choice: \(choices[1].exists)")
            if choices[1].exists {
                choices[1].tap()
                pause(1)
                print("TRIAL MENU \(menu): open after the second choice: \(choices[1].exists)")
                app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
                pause(1)
            }
            print("TRIAL MENU \(menu), on: \(button.frame)")
            print("TRIAL MENU events: \(app.staticTexts["events"].firstMatch.label)")
        }
        try recorder.shoot("chosen")
        for look in ScreenRecorder.Look.allCases {
            try recorder.restart(look, scene: "TextField/trial-menus")
            XCTAssertTrue(app.buttons["甲"].firstMatch.waitForExistence(timeout: 20))
            try recorder.shoot("grounds-\(look.rawValue)")
        }
    }

    func testZones() throws {
        let recorder = try open("trial-zones"), app = recorder.app
        XCTAssertTrue(app.staticTexts["都沒有 style"].firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        for page in 0..<2 {
            for picker in app.datePickers.allElementsBoundByIndex {
                let words = picker.buttons.allElementsBoundByIndex.map { "\($0.label) \($0.value ?? "")" }
                print("TRIAL ZONE \(page) picker \(picker.label): \(words)")
            }
            let texts = app.staticTexts.allElementsBoundByIndex.map { "\($0.identifier)=\($0.label)" }
            print("TRIAL ZONE \(page) texts: \(texts)")
            try recorder.shoot("zones-\(page)")
            app.window.swipeUp()
        }
    }

    func testPhotosInAStack() throws { try scrollAway("trial-photos") }
    func testPhotosInAList() throws { try scrollAway("trial-photos-list") }

    private func scrollAway(_ id: String) throws {
        let app = try open(id).app
        XCTAssertTrue(app.staticTexts["系統0 等"].firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        say("\(id) at first", app)
        for _ in 0..<4 { app.window.swipeUp(velocity: .fast) }
        for _ in 0..<7 { app.window.swipeDown(velocity: .fast) }
        say("\(id) just back", app)
        pause(16)
        say("\(id) later", app)
    }

    private func say(_ when: String, _ app: XCUIApplication) {
        for name in ["系統", "我們"] {
            let all = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name))
            print("TRIAL PHOTO \(when): \(all.allElementsBoundByIndex.map { "\($0.label) \($0.value ?? "")" })")
        }
    }

    func testMidnight() throws {
        let app = try open("trial-midnight").app
        let times = ["environment", "body"].map { app.staticTexts[$0].firstMatch }
        XCTAssertTrue(times[0].waitForExistence(timeout: 20), app.debugDescription)
        print("TRIAL MIDNIGHT before: \(times.map(\.label))")
        pause(3)
        print("TRIAL MIDNIGHT later: \(times.map(\.label))")
        app.buttons["午夜"].firstMatch.tap()
        pause(2)
        print("TRIAL MIDNIGHT after it: \(times.map(\.label))")
    }

    func testZhuyin() throws {
        let recorder = try open("trial-zhuyin"), app = recorder.app
        let log = app.staticTexts["log"].firstMatch
        for (name, send) in [("甲", "送出甲"), ("乙", "送出乙"), ("留言", "傳送")] {
            // A field outside of a `LabeledContent` has only what stands in it while it is empty.
            let field = app.descendants(matching: .any)
                .matching(NSPredicate(format: "placeholderValue == %@", name)).firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
            guard field.startWriting() else {
                print("TRIAL ZHUYIN \(name): no keyboard")
                continue
            }
            pause(1)
            if name == "甲" {
                print("TRIAL KEYS \(app.keys.allElementsBoundByIndex.map { "\($0.label) \($0.frame.origin)" })")
                print("TRIAL KEYBOARD \(app.keyboards.firstMatch.debugDescription)")
            }
            // ㄋㄧˇ, and where the keys stand on an iPhone when they have other names.
            for (key, x, y) in [("ㄋ", 88.0, 697.0), ("ㄧ", 248, 654), ("ˇ", 93, 611)] { press(key, CGVector(dx: x, dy: y), in: app) }
            pause(1)
            say("\(name) written", field, log)
            app.buttons[send].firstMatch.tap()
            pause(2)
            say("\(name) sent", field, log)
            print("TRIAL ZHUYIN \(name): can send again \(app.buttons[send].firstMatch.isEnabled)")
            press("ㄅ", CGVector(dx: 21, dy: 611), in: app)
            pause(1)
            say("\(name) goes on", field, log)
        }
        try recorder.shoot("keyboard")
    }

    private func press(_ key: String, _ place: CGVector, in app: XCUIApplication) {
        let named = app.keys[key].firstMatch
        if named.exists { return named.tap() }
        app.window.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
    }

    private func say(_ what: String, _ field: XCUIElement, _ log: XCUIElement) {
        print("TRIAL ZHUYIN \(what): 「\(field.exists ? "\(field.value ?? "")" : "is gone")」 \(log.exists ? log.label : "")")
    }
}
