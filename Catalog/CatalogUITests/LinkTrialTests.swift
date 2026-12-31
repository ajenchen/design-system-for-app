import SpecRecorderTesting
import XCTest

/// Temporary, see `LinkTrial`: somebody writes and holds a link. Every text is pressed until iOS has kept its menu
/// once, then nobody touches anything for twelve seconds.
@MainActor
final class LinkTrialTests: XCTestCase {
    func testMenuWhileWriting() throws {
        let name = "text-behaviour-trial-menu"
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted(name), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "RichText/trial-links"), app = recorder.app
        let keyboard = app.keyboards.firstMatch
        let folder = URL(filePath: try XCTUnwrap(ProcessInfo.processInfo.environment["RECORDING_DIR"]))
            .appending(path: name)
        for (text, words) in [("ios", "常見問題"), ("ios-bar", "交通方式"), ("ours", "借用須知")] {
            for time in 1...4 {
                try recorder.restart()
                let link = app.links[words]
                XCTAssertTrue(link.waitForExistence(timeout: 20), app.debugDescription)
                let frame = link.frame
                func place(_ x: CGFloat) -> XCUICoordinate {
                    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.midY))
                }
                place(frame.maxX + 60).tap()
                XCTAssertTrue(keyboard.waitForExistence(timeout: 30), "\(text): nobody writes")
                pause(2)
                // The page has moved for the keyboard.
                let now = link.frame
                print("TRIAL \(text) \(time): link at \(now), keyboard at \(keyboard.frame)")
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: now.midX, dy: now.midY))
                    .press(forDuration: 1.5)
                pause(12)
                let hasMenu = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '拷貝'")).firstMatch.exists
                // Without the audit of the recorder: over an open menu that ended the app.
                try app.screenshot().pngRepresentation.write(to: folder.appending(path: "\(text)-\(time).png"))
                let isThere = keyboard.exists
                if hasMenu {
                    app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.3)).tap()
                    pause(2)
                }
                app.buttons["show"].tap()
                pause(1)
                let log = app.staticTexts["trial-log"].label
                print("TRIAL \(text) \(time): menu after 12 s \(hasMenu), keyboard \(isThere)")
                print("TRIAL \(text) \(time): \(log)")
                // The menu came, whether it stayed or not.
                if log.contains("_UIContextMenuContainerView") { break }
            }
        }
        try recorder.shoot("end")
    }

    /// A field and a text of iOS, a few letters, a shake: sent by the test, then by the app itself.
    func testShake() throws {
        let name = "text-behaviour-trial-shake"
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted(name), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "RichText/trial-shake"), app = recorder.app
        for (place, isLine) in [("text", false), ("line", true)] {
            for way in ["test", "app"] {
                try recorder.restart()
                let field = isLine ? app.textFields.firstMatch : app.textViews.firstMatch
                XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
                field.tap()
                if !app.keyboards.firstMatch.waitForExistence(timeout: 40) {
                    field.tap()
                    guard app.keyboards.firstMatch.waitForExistence(timeout: 40) else {
                        XCTFail("\(place): nobody writes")
                        continue
                    }
                }
                pause(3)
                app.typeText("abc")
                pause(1)
                if way == "test" {
                    let shake = CFNotificationName("com.apple.UIKit.SimulatorShake" as CFString)
                    let center = CFNotificationCenterGetDarwinNotifyCenter()
                    CFNotificationCenterPostNotification(center, shake, nil, nil, true)
                } else {
                    app.buttons["shake here"].tap()
                }
                let question = app.alerts.firstMatch
                let asks = question.waitForExistence(timeout: 6)
                print("TRIAL shake \(place) \(way): asks \(asks), \(asks ? question.label : "-")")
                if asks { question.buttons.firstMatch.tap() }
                app.buttons["show"].tap()
                pause(1)
                print("TRIAL shake \(place) \(way): \(app.staticTexts["trial-log"].label)")
            }
        }
        try recorder.shoot("end")
    }

    /// Where iOS puts the tip of a button in the title bar.
    func testTipInTitleBar() throws {
        let name = "tip-trial"
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted(name, devices: ["ipad", "duo"]), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "Tip/trial-toolbar"), app = recorder.app
        for way in ["", "-label", "-words"] {
            try recorder.restart(scene: "Tip/trial-toolbar" + way)
            let button = app.buttons["選取件地點"].firstMatch
            let tip = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS '只看附近的器材'")).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 20), app.debugDescription)
            let isThere = tip.waitForExistence(timeout: 12)
            print("TRIAL tip\(way): there \(isThere), tip \(isThere ? tip.frame : .zero), button \(button.frame)")
            try recorder.shoot("tip\(way)")
        }
    }

    private func pause(_ seconds: TimeInterval) { RunLoop.current.run(until: .now + seconds) }
}
