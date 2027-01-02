import SpecRecorderTesting
import XCTest

/// TRIAL: what each way does when somebody who is choosing rows folds an iPhone Duo.
@MainActor
final class ChoosingWaysTests: XCTestCase {
    func testWay6() throws { try look("6") }
    func testWay7() throws { try look("7") }
    func testWay8() throws { try look("8") }
    func testWay9() throws { try look("9") }

    private func look(_ way: String) throws {
        try skipUnlessWanted("choosing-ways-\(way)", in: "none", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("choosing-ways-\(way)", scene: "List/reports"), app = recorder.app
        app.terminate()
        app.launchEnvironment["WAY"] = way
        try recorder.restart()
        let edit = app.buttons["編輯"].firstMatch, done = app.buttons["完成"].firstMatch
        let bar = app.navigationBars["已選取1件"].firstMatch
        let row = app.row("水管漏水"), opened = app.row("大門關不緊")
        let page = app.staticTexts["要用力推才扣得上，晚上會被風吹開。"].firstMatch
        func say(_ moment: String) {
            pause(1.5)
            let log = app.staticTexts["trial-log"].firstMatch
            print("TRIAL way \(way) \(moment): row \(row.exists && row.isHittable), chosen \(bar.exists), page \(page.exists && page.isHittable)"
                + " | \(log.exists ? log.label : "no log")")
            if moment == "5 folded" { try? recorder.shoot("folded") }
        }
        func turn(_ angle: Double, _ moment: String) throws {
            try recorder.turnHinge(to: angle)
            say(moment)
        }
        func tap(_ one: XCUIElement, _ moment: String) {
            guard one.exists, one.isHittable else { return print("TRIAL way \(way) \(moment): cannot be tapped") }
            one.tap()
            say(moment)
        }
        XCTAssertTrue(opened.waitForExistence(timeout: 20), app.debugDescription)
        say("1 start")
        tap(opened, "2 opened")
        tap(edit, "3 edit")
        tap(row, "4 chosen")
        try turn(0, "5 folded")
        try turn(180, "6 open again")
        try turn(0, "7 folded again")
        if page.exists, page.isHittable { tap(app.back, "7b back") }
        tap(done, "8 done")
        tap(opened, "9 tapped the open row")
        tap(app.back, "a back")
        tap(edit, "b edit folded")
        tap(row, "c chosen folded")
        try turn(180, "d opened choosing")
        try turn(0, "e folded choosing")
        try turn(180, "f open at last")
        tap(done, "g done open")
        try turn(0, "h folded with a page")
    }

    /// What Messages of iOS shows when somebody who is choosing conversations folds the phone, with one open beside the list.
    func testChoosingInMessages() throws {
        try skipUnlessWanted("choosing-apple", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("The apps of iOS may look different", options: options)
        let folder = URL(filePath: try XCTUnwrap(ProcessInfo.processInfo.environment["RECORDING_DIR"])).appending(path: "choosing-apple")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The app of the recorder is not the one on the screen, so it cannot tell when the phone is folded.
        let hinge = folder.deletingLastPathComponent().deletingLastPathComponent().appending(path: "hinge-next")
        func fold(_ degrees: Double) {
            try? Data("\(Int(degrees))".utf8).write(to: hinge, options: .atomic)
            for _ in 0..<240 where FileManager.default.fileExists(atPath: hinge.path) { pause(0.25) }
            pause(4)
        }
        fold(180)
        let app = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")
        app.launchArguments = ["-AppleLanguages", "(zh-Hant-TW)", "-AppleLocale", "zh_TW"]
        func keep(_ step: String) {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "messages-\(step).png"))
            let buttons = app.buttons.allElementsBoundByIndex.prefix(40).filter(\.isHittable).map(\.label)
            print("TRIAL messages \(step): bars \(app.navigationBars.allElementsBoundByIndex.map(\.identifier)), buttons \(buttons)")
        }
        func tap(_ words: [String]) {
            let one = app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN {9, 54, 48} AND label IN %@", words)).firstMatch
            guard one.waitForExistence(timeout: 3) else { return print("TRIAL messages: nothing is called \(words)") }
            one.tap()
            pause(2)
        }
        app.launch()
        pause(5)
        for _ in 0..<3 {
            let next = app.buttons.matching(NSPredicate(format: "label IN {'繼續', '以後再說', '稍後再說', '好', '以後', '不允許'}")).firstMatch
            guard next.waitForExistence(timeout: 1) else { break }
            next.tap()
            pause(2)
        }
        keep("1-open")
        app.cells.element(boundBy: 0).tap()
        pause(2)
        keep("2-page")
        tap(["編輯", "Edit"])
        keep("3-menu")
        tap(["選取訊息", "選擇訊息", "選取對話", "Select Messages"])
        keep("4-choosing")
        app.cells.element(boundBy: 1).tap()
        pause(2)
        keep("5-chosen")
        fold(0)
        keep("6-folded")
        fold(180)
        keep("7-open-again")
        fold(0)
        keep("8-folded-again")
        fold(180)
        app.terminate()
    }

    /// A question is open on the page beside the list, and somebody folds the phone: ours and a page of iOS alone.
    func testQuestionWhileFolding() throws {
        try skipUnlessWanted("question-fold", in: "none", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("question-fold", scene: "List/reports"), app = recorder.app
        let delete = app.buttons["刪除通報"].firstMatch, question = app.staticTexts["要刪除這筆通報嗎？"].firstMatch
        for way in ["pure", "7"] {
            app.terminate()
            app.launchEnvironment["WAY"] = way
            try recorder.restart()
            func say(_ moment: String) {
                pause(1.5)
                print("TRIAL question \(way) \(moment): question \(question.exists && question.isHittable), button \(delete.exists && delete.isHittable),"
                    + " asks \(app.staticTexts["正在問"].exists), asks not \(app.staticTexts["沒有在問"].exists)")
                try? recorder.shoot("\(way)-\(moment)")
            }
            XCTAssertTrue(delete.waitForExistence(timeout: 20), app.debugDescription)
            delete.tap()
            say("1-asked")
            try recorder.turnHinge(to: 0)
            say("2-folded")
            if delete.exists, delete.isHittable { delete.tap() }
            say("3-asked-again")
            try recorder.turnHinge(to: 180)
            say("4-opened")
        }
    }

    /// The same in Contacts.
    func testQuestionInContacts() throws {
        try skipUnlessWanted("question-apple", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("The apps of iOS may look different", options: options)
        let folder = URL(filePath: try XCTUnwrap(ProcessInfo.processInfo.environment["RECORDING_DIR"])).appending(path: "question-apple")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let hinge = folder.deletingLastPathComponent().deletingLastPathComponent().appending(path: "hinge-next")
        func fold(_ degrees: Double) {
            try? Data("\(Int(degrees))".utf8).write(to: hinge, options: .atomic)
            for _ in 0..<240 where FileManager.default.fileExists(atPath: hinge.path) { pause(0.25) }
            pause(4)
        }
        fold(180)
        let app = XCUIApplication(bundleIdentifier: "com.apple.MobileAddressBook")
        app.launchArguments = ["-AppleLanguages", "(zh-Hant-TW)", "-AppleLocale", "zh_TW"]
        func keep(_ step: String) {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "contacts-\(step).png"))
            print("TRIAL contacts \(step): question \(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '確定要刪除'")).count)")
        }
        app.launch()
        pause(5)
        for _ in 0..<3 {
            let next = app.buttons.matching(NSPredicate(format: "label IN {'繼續', '以後再說', '稍後再說', '好', '以後', '不允許'}")).firstMatch
            guard next.waitForExistence(timeout: 1) else { break }
            next.tap()
            pause(2)
        }
        keep("1-open")
        app.buttons["編輯"].firstMatch.tap()
        pause(2)
        let delete = app.descendants(matching: .any).matching(NSPredicate(format: "label == '刪除聯絡人'")).firstMatch
        for _ in 0..<8 where !(delete.exists && delete.isHittable) {
            app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.8))
                .press(forDuration: 0.05, thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.2)))
            pause(0.5)
        }
        keep("2-editing")
        delete.tap()
        pause(2)
        keep("3-asked")
        fold(0)
        keep("4-folded")
        fold(180)
        keep("5-open-again")
        app.terminate()
    }
}
