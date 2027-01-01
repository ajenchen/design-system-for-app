import SpecRecorderTesting
import XCTest

/// What was just done can be taken back in the title bar.
@MainActor
final class UndoTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }
    private var undo: XCUIElement { app.buttons["還原移除"].firstMatch }
    /// The button when nothing is left to take back.
    private var grey: XCUIElement { app.buttons["還原"].firstMatch }

    private func open(_ example: String, devices: [String]? = nil) throws {
        continueAfterFailure = false
        try skipUnlessWanted("undo-\(example)", in: "Undo", devices: devices)
        recorder = try ScreenRecorder("undo-\(example)-measured", scene: "Undo/\(example)")
    }

    /// Not `swipeLeft()`: a swipe across the whole row deletes it at once.
    private func delete(_ name: String) {
        let row = app.cells.containing(.staticText, identifier: name).firstMatch
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        let end = start.withOffset(CGVector(dx: -150, dy: 0))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        let button = app.buttons["刪除"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "The button behind the row")
        button.tap()
    }

    /// The page opens with one thing to take back. A second one comes on top of it.
    func testOneAfterTheOther() throws {
        try open("list")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let row = app.staticTexts["露營燈"].firstMatch
        delete("露營燈")
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "The row is gone")
        undo.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The last one is back")
        XCTAssertTrue(undo.exists, "The one before it can still be taken back")
        undo.tap()
        XCTAssertTrue(app.staticTexts["投影機"].waitForExistence(timeout: 5), "So is the first one")
        XCTAssertTrue(grey.waitForExistence(timeout: 5), "It stays")
        XCTAssertFalse(grey.isEnabled, "Nothing is left to take back")
    }

    /// On the page people land on when the one they did it on closes.
    func testOnThePageOneLandsOn() throws {
        try open("list")
        app.staticTexts["露營燈"].firstMatch.tap()
        let remove = app.buttons["從喜好項目中移除"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        remove.tap()
        XCTAssertTrue(app.staticTexts["露營燈"].waitForNonExistence(timeout: 10), "The row is gone")
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "The button on the page before")
        undo.tap()
        XCTAssertTrue(app.staticTexts["露營燈"].waitForExistence(timeout: 5), "It is back")
    }

    /// As in Notes it comes before 分享, on glass of its own. When nothing is left to take back it stays, so that 分享 does
    /// not move under the finger: on a folded iPhone Duo the buttons stand below each other.
    func testBesideOtherButtons() throws {
        try open("detail", devices: ["duo-folded"])
        let undo = app.buttons["還原歸還"].firstMatch
        let share = app.button(beginningWith: "分享")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let (before, place) = (share.frame, undo.frame)
        let isApart = place.maxX + 8 < before.minX || place.maxY + 8 < before.minY
        XCTAssertTrue(isApart, "Before the other one, and apart from it: \(place), \(before)")
        undo.tap()
        XCTAssertTrue(grey.waitForExistence(timeout: 5), "It stays")
        XCTAssertFalse(grey.isEnabled, "Nothing is left to take back")
        for (now, was) in [(grey.frame, place), (share.frame, before)] {
            XCTAssertEqual(now.midX, was.midX, accuracy: 1, "Both stay where they are")
            XCTAssertEqual(now.midY, was.midY, accuracy: 1, "Both stay where they are")
        }
        let state = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '借出中'")).firstMatch
        XCTAssertTrue(state.waitForExistence(timeout: 5), "The page says what was taken back")
    }

    /// What a sheet covers does not change behind it.
    func testNothingIsTakenBackBehindASheet() throws {
        try open("behind-sheet")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        app.buttons["查看借用規則"].firstMatch.tap()
        let sheet = app.navigationBars["借用規則"].firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "The sheet")
        app.typeKey("z", modifierFlags: .command)
        shake()
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 3), "iOS asks nothing about the page behind")
        sheet.buttons.firstMatch.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10), "The sheet is gone")
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Nothing was taken back behind it")
        let row = app.staticTexts["投影機"].firstMatch
        XCTAssertFalse(row.exists, "Nothing came back behind it")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Now it is taken back")
    }

    /// iOS takes the title bar away during a search, unless the page asks for it.
    func testWhileSearching() throws {
        try open("searching")
        for example in ["Undo/searching-ios", "Undo/searching"] {
            try recorder.restart(scene: example)
            let field = app.searchFields["搜尋喜好項目"].firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.write("燈")
            let row = app.staticTexts["露營燈"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5), "What was found")
            delete("露營燈")
            let isShown = undo.waitForExistence(timeout: 3) && undo.isHittable
            let bars = app.navigationBars.allElementsBoundByIndex.map(\.frame)
            print("UNDO \(example): \(isShown), keyboard \(app.keyboards.firstMatch.exists), bars \(bars)")
            guard example == "Undo/searching" else { continue }
            XCTAssertTrue(isShown, "The button during a search")
            undo.tap()
            XCTAssertTrue(row.waitForExistence(timeout: 5), "It is back among what was found")
        }
        // While somebody writes a shake takes back the letters. Afterwards it is about the page again.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["取消", "關閉"])).firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "The search is over")
        takeBackByShaking("投影機")
    }

    /// What is done in a sheet is taken back there too.
    func testShakingInASheet() throws {
        try open("sheet")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        takeBackByShaking("無線麥克風")
    }

    /// iOS takes back the same as the button, as long as the button is there. Three fingers go the same way in iOS, but
    /// a test has only two.
    func testTakingBackWithoutTheButton() throws {
        try open("list")
        // Each way tells for itself whether it works.
        continueAfterFailure = true
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "The button")
        let (first, last) = (app.staticTexts["投影機"].firstMatch, app.staticTexts["露營燈"].firstMatch)

        app.buttons["借用中"].firstMatch.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "Another page")
        app.typeKey("z", modifierFlags: .command)
        app.buttons["喜好項目"].firstMatch.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "What was done on this page is not taken back on another")
        XCTAssertFalse(first.exists, "Nothing came back")

        delete("露營燈")
        XCTAssertTrue(last.waitForNonExistence(timeout: 5), "The row is gone")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(last.waitForExistence(timeout: 5), "⌘Z takes back the last one")
        XCTAssertFalse(first.exists, "Only that one")

        takeBackByShaking("投影機")
        XCTAssertTrue(grey.waitForExistence(timeout: 5), "It stays")
        XCTAssertFalse(grey.isEnabled, "Nothing is left to take back")
        shake()
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 3), "The button is grey, and iOS asks nothing")
    }

    /// Only for a trial: the first two questions after a shake on a phone, and what the app and iOS did.
    func testFirstShake() throws {
        let words = (ProcessInfo.processInfo.environment["TRIAL"] ?? "").split(separator: " ").map(String.init)
        guard words.count == 3 else { throw XCTSkip("Only for a trial") }
        let (round, scene, waits) = (words[0], words[1], words[2] == "waits")
        recorder = try ScreenRecorder("undo-list-measured", scene: "Undo/\(scene)")
        let trace = URL(fileURLWithPath: (app.launchEnvironment["SPEC_RECORDER_OUTPUT"] ?? "") + ".trace")
        let pictures = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RECORDING_DIR"] ?? "").appending(path: "undo-trial")
        try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        let row = app.staticTexts[scene == "sheet" ? "無線麥克風" : "投影機"].firstMatch, question = app.alerts.firstMatch
        let named = app.descendants(matching: .any).matching(NSPredicate(format: "label == '還原移除'")).firstMatch
        let note = { (words: String) in
            print("SHAKE \(String(format: "%.3f", Date().timeIntervalSince1970)) test: \(words)")
        }
        let shoot = { (name: String) in
            _ = try? XCUIScreen.main.screenshot().pngRepresentation.write(to: pictures.appending(path: "\(round)-\(name).png"))
        }
        var said: [String] = []
        for time in 1...2 {
            if time > 1 { try recorder.restart(scene: "Undo/\(scene)") }
            XCTAssertTrue(named.waitForExistence(timeout: 20), "Something to take back")
            pause(1)
            note("round \(round), \(scene), question \(time)")
            shake()
            guard question.waitForExistence(timeout: 8) else {
                said.append("nobody asked")
                shoot("\(time)-nobody")
                continue
            }
            if waits { pause(3) }
            shoot("\(time)-question")
            question.buttons["還原"].firstMatch.tap()
            note("tapped")
            shoot("\(time)-tapped")
            let isBack = row.waitForExistence(timeout: 5)
            note("later: back \(isBack), question \(question.exists), can be tapped \(named.exists && named.isHittable)")
            shoot("\(time)-later")
            said.append(isBack ? "back" : "NOT BACK")
            if !isBack { print("SHAKE TREE \(app.debugDescription)") }
            pause(2)
            for line in (try? String(contentsOf: trace, encoding: .utf8))?.split(separator: "\n") ?? [] { print("SHAKE \(line)") }
            try? FileManager.default.removeItem(at: trace)
        }
        print("SHAKE RESULT \(words.joined(separator: " ")): \(said)")
        print("recorded undo-list \(round)")
    }

    private func takeBackByShaking(_ name: String) {
        shake()
        let question = app.alerts.firstMatch
        guard question.waitForExistence(timeout: 5) else { return XCTFail("iOS asks after a shake") }
        print("UNDO \(question.label), \(question.buttons.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(question.label, "還原移除", "It names what the button names")
        question.buttons["還原"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[name].firstMatch.waitForExistence(timeout: 5), "A shake takes it back")
    }

    /// What the menu of the simulator does for a shake.
    private func shake() {
        let name = CFNotificationName("com.apple.UIKit.SimulatorShake" as CFString)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, nil, nil, true)
    }
}
