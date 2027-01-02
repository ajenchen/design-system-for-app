import SpecRecorderTesting
import XCTest

/// What did not arrive is sent again with one tap, as in the downloads of Safari, and asks nothing.
@MainActor
final class AttachmentTests: XCTestCase {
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
    }

    /// Calendar says 移除 for a file of an event, and 刪除 is what `onDelete` would say. The minus of 編輯 shows it too.
    func testFileIsTakenAwayWithTheWordOfCalendar() throws {
        try skipUnlessWanted("attachment-files", in: "Attachment")
        let app = try ScreenRecorder("attachment-away-test", scene: "Attachment/files").app
        func file(_ name: String) -> XCUIElement { app.button(beginningWith: name) }
        func takeAway(_ name: String, _ open: () -> Void) {
            open()
            let button = app.buttons["移除"].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "\(name): \(app.debugDescription)")
            XCTAssertFalse(app.buttons["刪除"].exists)
            button.tap()
            XCTAssertTrue(file(name).waitForNonExistence(timeout: 5), "\(name) is still there")
        }
        XCTAssertTrue(file("筆記.txt").waitForExistence(timeout: 10), app.debugDescription)
        takeAway("筆記.txt") { file("筆記.txt").swipeLeft(velocity: .slow) }
        app.navigationBars.buttons["還原移除"].firstMatch.tap()
        XCTAssertTrue(file("筆記.txt").waitForExistence(timeout: 5), "Nobody is asked, so it has to come back")
        takeAway("書架草圖.png") {
            app.navigationBars.buttons["編輯"].firstMatch.tap()
            app.images.matching(NSPredicate(format: "identifier == %@", "minus.circle.fill")).firstMatch.tap()
        }
    }
}
