import SpecRecorderTesting
import XCTest

/// What did not arrive is sent again with one tap, as in the downloads of Safari, and asks nothing.
@MainActor
final class AttachmentTests: XCTestCase {
    private var app: XCUIApplication!

    func testOneTapSendsAgain() throws {
        try skipUnlessWanted("attachment-uploading", in: "Attachment")
        let app = try ScreenRecorder("attachment-again-test", scene: "Attachment/uploading").app
        for name in ["老師的提醒.m4a", "上漆"] {
            let again = app.buttons["\(name)，再試一次"].firstMatch
            XCTAssertTrue(again.waitForExistence(timeout: 10), name)
            XCTAssertGreaterThanOrEqual(min(again.frame.width, again.frame.height), 43.9, name)
            again.tap()
            let stop = app.buttons["取消上傳\(name)"].firstMatch
            XCTAssertTrue(stop.waitForExistence(timeout: 5), "\(name) is on its way again")
            XCTAssertGreaterThanOrEqual(min(stop.frame.width, stop.frame.height), 43.9, name)
        }
        // Trying again would not help, so nothing offers it.
        XCTAssertTrue(app.staticTexts["上課照片.zip，超過50 MB，請換小一點的檔案"].exists)
        XCTAssertFalse(app.buttons["上課照片.zip，再試一次"].exists)
        // The × stops the upload, and what was stopped is gone.
        let stop = app.buttons["取消上傳木工入門.pdf"].firstMatch
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.buttons["木工入門.pdf，再試一次"].exists)
        // None of it was sent, so nobody is asked. Nothing stays behind, not even the title.
        app.buttons["取消上傳老師的提醒.m4a"].firstMatch.tap()
        let waiting = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '材料清單.xlsx'")).firstMatch
        waiting.press(forDuration: 1)
        app.buttons["移除"].firstMatch.tap()
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 5), "A long press does not do what the swipe does")
        app.staticTexts["上課照片.zip，超過50 MB，請換小一點的檔案"].firstMatch.swipeLeft(velocity: .slow)
        app.buttons["移除"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["檔案"].waitForNonExistence(timeout: 5), app.debugDescription)
        // A photo that cannot be sent is still on this phone. A tap opens it, and sends it again only where that helps.
        app.buttons["完成的書架"].firstMatch.tap()
        let preview = app.otherElements["QLPreviewControllerView"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 20), app.debugDescription)
    }

    /// Calendar says 移除 for a file of an event, and 刪除 is what `onDelete` would say. The minus of 編輯 shows it too.
    func testFileIsTakenAwayWithTheWordOfCalendar() throws {
        try skipUnlessWanted("attachment-files", in: "Attachment")
        app = try ScreenRecorder("attachment-away-test", scene: "Attachment/files").app
        XCTAssertTrue(file("筆記.txt").waitForExistence(timeout: 10), app.debugDescription)
        let ways: [() -> Void] = [
            { self.file("筆記.txt").swipeLeft(velocity: .slow) }, { self.file("筆記.txt").press(forDuration: 1) },
        ]
        for way in ways {
            takeAway("筆記.txt", way)
            app.navigationBars.buttons["還原移除"].firstMatch.tap()
            XCTAssertTrue(file("筆記.txt").waitForExistence(timeout: 5), "Nobody is asked, so it has to come back")
        }
        let minus = app.images.matching(NSPredicate(format: "identifier == %@", "minus.circle.fill")).firstMatch
        takeAway("書架草圖.png") {
            app.navigationBars.buttons["編輯"].firstMatch.tap()
            minus.tap()
        }
        takeAway("筆記.txt") { minus.tap() }
        let title = app.staticTexts["我附上的"].firstMatch
        XCTAssertTrue(title.waitForNonExistence(timeout: 5), "A title with nothing below it")
        app.navigationBars.buttons["還原移除"].firstMatch.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5) && file("筆記.txt").exists, app.debugDescription)
    }

    /// In the largest text these rows come back below what the screen shows.
    func testFileThatCameBackIsSeen() throws {
        try skipUnlessWanted("attachment-files", in: "Attachment")
        let recorder = try ScreenRecorder("attachment-back-test", scene: "Attachment/files")
        app = recorder.app
        try recorder.restart(.largest)
        XCTAssertTrue(app.staticTexts["工作坊講義"].waitForExistence(timeout: 10), app.debugDescription)
        func isSeen(_ name: String) -> Bool { file(name).exists && app.window.frame.contains(file(name).frame) }
        let names = ["筆記.txt", "書架草圖.png"]
        for _ in 0..<5 where !isSeen(names[0]) {
            app.flickUp()
            _ = try app.standing()
        }
        for name in names { takeAway(name) { file(name).swipeLeft(velocity: .slow) } }
        for name in names.reversed() {
            app.navigationBars.buttons["還原移除"].firstMatch.tap()
            XCTAssertTrue(becomesTrue(every: 0.25) { isSeen(name) }, "\(name): \(app.debugDescription)")
        }
    }

    /// While the list is edited, iOS says 移除 before the name.
    private func file(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }

    private func takeAway(_ name: String, _ open: () -> Void) {
        open()
        let button = app.buttons["移除"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "\(name): \(app.debugDescription)")
        XCTAssertFalse(app.buttons["刪除"].exists)
        button.tap()
        XCTAssertTrue(file(name).waitForNonExistence(timeout: 5), "\(name) is still there")
    }
}
