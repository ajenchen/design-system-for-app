import SpecRecorderTesting
import XCTest

/// What people can touch and what VoiceOver reads where there is nothing to show yet, and where something is wrong.
@MainActor
final class FeedbackTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }

    private func open(_ name: String, of component: String, _ example: String) throws {
        continueAfterFailure = false
        try skipUnlessWanted(name, in: component)
        recorder = try ScreenRecorder("\(name)-measured", scene: "\(component)/\(example)")
    }

    /// The text is 22 high. A finger that lands above it still hits the button.
    func testTargetOfTextButton() throws {
        try open("contentstate-filtered", of: "ContentState", "filtered")
        let button = app.buttons["移除過濾條件"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        // iOS gives 43.99999.
        XCTAssertGreaterThanOrEqual(button.frame.height, 43.9)
        XCTAssertGreaterThanOrEqual(button.frame.width, 43.9)
        button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 2)).tap()
        XCTAssertTrue(app.staticTexts["露營燈"].firstMatch.waitForExistence(timeout: 5), "All rows are back")
    }

    /// A larger target takes no room: what stands below the button is as far down as with the button of iOS.
    func testRoomOfTouchTarget() throws {
        try open("button-target", of: "Button", "target")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look == .largest { try recorder.restart(.largest) }
            XCTAssertTrue(app.staticTexts["沒有器材"].firstMatch.waitForExistence(timeout: 10))
            let (native, ours) = (columnOfTargets(isLeft: true), columnOfTargets(isLeft: false))
            XCTAssertEqual(native.count, 7, "\(look)")
            XCTAssertEqual(ours.count, native.count, "\(look)")
            for (one, other) in zip(native, ours) {
                XCTAssertEqual(one.name, other.name, "\(look)")
                XCTAssertEqual(one.middle, other.middle, accuracy: 0.7, "\(one.name), \(look)")
            }
            for button in app.buttons.matching(identifier: "借出").allElementsBoundByIndex.map(\.frame)
            where button.midX > app.window.frame.midX {
                XCTAssertGreaterThanOrEqual(button.height, 43.9, "\(look)")
            }
        }
    }

    /// A tap at the lower end of the first of two actions does not do the second.
    func testActionsDoNotOverlap() throws {
        try open("permissionrequest-refused-screen", of: "PermissionRequest", "refused-screen")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look == .largest { try recorder.restart(.largest) }
            let buttons = ["前往「設定」", "改從照片挑選"].map { app.buttons[$0].firstMatch }
            XCTAssertTrue(buttons[1].waitForExistence(timeout: 10), app.debugDescription)
            let frames = buttons.map(\.frame)
            for frame in frames { XCTAssertGreaterThanOrEqual(frame.height, 43.9, "\(look)") }
            XCTAssertEqual(frames[1].minY, frames[0].maxY, accuracy: 0.4, "\(look)")
        }
    }

    /// How far below the title everything is, from top to bottom.
    private func columnOfTargets(isLeft: Bool) -> [(name: String, middle: CGFloat)] {
        let names = ["沒有器材", "借出", "整頁的下面", "頁面的下面", "清單的下面"]
        let named = NSPredicate(format: "label IN %@", names)
        let all = [app.staticTexts, app.buttons].flatMap { $0.matching(named).allElementsBoundByIndex }
            .map { (name: $0.label, frame: $0.frame) }
            .filter { ($0.frame.midX < app.window.frame.midX) == isLeft }
            .sorted { $0.frame.midY < $1.frame.midY }
        guard let title = all.first else { return [] }
        return all.map { ($0.name, $0.frame.midY - title.frame.midY) }
    }

    /// Who can allow it is told before, and that they were asked afterwards. Nobody can ask twice.
    func testAskingForAccess() throws {
        try open("contentstate-no-permission", of: "ContentState", "no-permission")
        let ask = app.buttons["請求取用權"].firstMatch
        XCTAssertTrue(ask.waitForExistence(timeout: 10))
        ask.tap()
        XCTAssertTrue(app.staticTexts["要求已傳送給東館櫃台。"].firstMatch.waitForExistence(timeout: 5), "It was asked")
        XCTAssertFalse(ask.exists, "The button")
    }

    /// The button says that it is working, and asks again when it did not help.
    func testTryingAgain() throws {
        try open("contentstate-section", of: "ContentState", "section")
        let retry = app.buttons["再試一次"].firstMatch
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(retry.frame.width, app.window.frame.width * 0.8, "The whole row")
        retry.tap()
        // Not `waitForExistence`: that looks for the first time after a second, and on a slow Mac it is done by then.
        XCTAssertTrue(becomesTrue { app.buttons["重試中⋯"].firstMatch.exists }, "It is working")
        XCTAssertTrue(retry.waitForExistence(timeout: 10), "It can be tried once more")
    }

    /// VoiceOver finds one element, and none of the texts that only keep the room.
    func testRowsThatAreNotThereYet() throws {
        try open("progress-skeleton", of: "Progress", "skeleton")
        let all = app.descendants(matching: .any)
        XCTAssertTrue(all["正在載入器材"].firstMatch.waitForExistence(timeout: 10), "What is on its way")
        XCTAssertFalse(app.staticTexts["露營燈"].exists, "A row that is not there yet")
    }

    /// iOS reads the label, the value and a button in the label of a `ProgressView` as one thing.
    func testStoppingALongJob() throws {
        try open("progress-long-job", of: "Progress", "long-job")
        let stop = app.buttons["取消上傳"].firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 10), "An element of its own")
        XCTAssertGreaterThan(stop.frame.width, app.window.frame.width * 0.8, "The whole row")
    }

    /// VoiceOver reads title, state and message in one go. The next step is a row, and all of it can be tapped.
    func testNotices() throws {
        try open("notice-kinds", of: "Notice", "kinds")
        let texts = ["借用紀錄", "尚未同步", "從昨天開始的借用還沒存到伺服器。"]
        let said = NSCompoundPredicate(andPredicateWithSubpredicates: texts.map {
            NSPredicate(format: "label CONTAINS %@", $0)
        })
        let notice = app.descendants(matching: .any).matching(said).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "One element")
        let step = app.buttons["看借用中的器材"].firstMatch
        XCTAssertGreaterThan(step.frame.width, app.window.frame.width * 0.8, "The whole row")
        app.buttons["再試一次"].firstMatch.tap()
        // Not `waitForExistence`: that looks for the first time after a second, and on a slow Mac it is done by then.
        XCTAssertTrue(becomesTrue { app.buttons["重試中⋯"].firstMatch.exists }, "It is working")
    }

    /// A page that Screen Time does not allow, and what Safari says after somebody asked for it.
    func testPageThatIsNotAllowed() throws {
        let settings = try SystemApp.start("restricted", "Preferences", self)
        settings.tapBelow("螢幕使用時間")
        settings.pause(2)
        settings.shoot("screen-time")
        settings.tapBelow("App與網站")
        settings.shoot("apps")
        settings.tapBelow("取用限制", "限制", "內容限制")
        settings.shoot("limits")
        settings.tapBelow("過濾", "網頁內容", "網站")
        settings.shoot("filter")
        guard settings.tap("只限已核准的網站", "只限核准的網站", "只允許核准的網站", "僅限允許的網站") else { return }
        addTeardownBlock { @MainActor in
            settings.app.activate()
            settings.tap("限制成人網站")
        }
        settings.shoot("chosen")
        // iOS 27 says that one has to confirm being of age before this can change. In the simulator it stays.
        let kept = settings.app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '已封鎖已知的成人網站'"))
        guard !kept.firstMatch.exists else { return print("SYSTEM restricted: iOS did not change the choice") }
        let safari = try SystemApp.start("restricted", "mobilesafari", self)
        safari.app.open(try XCTUnwrap(URL(string: "https://example.com")))
        safari.pause(4)
        safari.shoot("page-before")
        safari.tap("請求取用權", "要求取用權", "允許網站")
        safari.shoot("page-asked")
        print("recorded system-screens-restricted")
    }
}
