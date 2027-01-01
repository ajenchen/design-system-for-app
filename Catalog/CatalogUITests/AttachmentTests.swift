import Network
import SpecRecorderTesting
import UIKit
import XCTest

/// What did not arrive is sent again with one tap, as in the downloads of Safari, and asks nothing.
@MainActor
final class AttachmentTests: XCTestCase {
    func testOneTapSendsAgain() throws {
        try XCTSkipUnless(
            ScreenRecorder.isWanted("attachment-uploading", in: "Attachment"), "This run does not record it"
        )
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
        try XCTSkipUnless(ScreenRecorder.isWanted("attachment-files", in: "Attachment"), "This run does not record it")
        let app = try ScreenRecorder("attachment-away-test", scene: "Attachment/files").app
        func file(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        }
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
        takeAway("書架草圖.png") {
            app.navigationBars.buttons["編輯"].firstMatch.tap()
            app.images.matching(NSPredicate(format: "identifier == %@", "minus.circle.fill")).firstMatch.tap()
        }
    }

    /// A file that belongs to an event of Calendar: the nearest thing in iOS to a file of ours that has arrived.
    ///
    ///     Record now: system-screens-calendar-attachment on iphone
    func testFileOfEvent() throws {
        // Calendar takes no file of a kind that iOS does not know, as those of a speed test.
        let server = try fileServer("木工入門.pdf", port: 8099)
        defer { server.cancel() }
        let safari = try SystemApp.start("calendar-attachment", "mobilesafari", self)
        let field = safari.app.textFields.firstMatch
        if field.waitForExistence(timeout: 10) {
            field.tap()
            safari.type("http://127.0.0.1:8099/file.pdf\n")
            safari.pause(8)
            safari.tap("下載", "Download")
            safari.pause(5)
        }
        let calendar = try SystemApp.start("calendar-attachment", "mobilecal", self)
        calendar.tap("add-button", "加入", "新增")
        calendar.write("工作坊", in: "標題")
        // The row has to come out from under the keyboard, or the tap lands on a key.
        let add = calendar.app.buttons["add-attachment-cell"].firstMatch
        let keyboard = calendar.app.keyboards.firstMatch
        for _ in 0..<4 where keyboard.exists && (!add.exists || add.frame.maxY > keyboard.frame.minY) {
            calendar.app.window.swipeUp(velocity: .slow)
            calendar.pause(1)
        }
        guard calendar.tapBelow("add-attachment-cell", "加入附件⋯") else { return }
        // The page with the files is white for some seconds, and then shows those that were opened lately.
        let browse = calendar.app.tabBars.buttons["瀏覽"]
        if browse.waitForExistence(timeout: 20) {
            browse.tap()
            calendar.pause(3)
        }
        calendar.shoot("places")
        calendar.tap("我的iPhone", "我的iPad", "DOC.sidebar.item.我的iPhone", isNeeded: false)
        func open(_ name: String) {
            // Beside each other a name takes no tap, its picture does.
            calendar.row(name)?.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
            calendar.pause(3)
        }
        open("Downloads")
        let name = "木工入門"
        if calendar.row(name) == nil {
            calendar.shoot("not-opened")
            calendar.app.tabBars.buttons["最近項目"].tap()
            calendar.pause(5)
        }
        calendar.shoot("folder")
        open(name)
        calendar.tap("打開", "開啟", "Open", isNeeded: false)
        calendar.shoot("added")
        calendar.row(name)?.swipeLeft()
        calendar.pause(1)
        calendar.shoot("swiped")
        calendar.tap("add-button", "完成")
        calendar.pause(2)
        calendar.row("工作坊")?.tap()
        calendar.pause(2)
        calendar.shoot("event")
        calendar.row(name)?.tap()
        calendar.pause(3)
        calendar.shoot("opened")
        print("recorded system-screens-calendar-attachment")
    }

    /// Answers everything with a page of a PDF, which Safari puts into the downloads.
    private func fileServer(_ name: String, port: NWEndpoint.Port) throws -> NWListener {
        let page = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { context in
            context.beginPage()
            (name as NSString).draw(at: CGPoint(x: 72, y: 72), withAttributes: [.font: UIFont.systemFont(ofSize: 32)])
        }
        let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
        let head = [
            "HTTP/1.1 200 OK", "Content-Type: application/pdf", "Content-Length: \(page.count)",
            "Content-Disposition: attachment; filename*=UTF-8''\(encoded)", "Connection: close", "", "",
        ]
        let answer = Data(head.joined(separator: "\r\n").utf8) + page
        let listener = try NWListener(using: .tcp, on: port)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { _, _, _, _ in
                connection.send(content: answer, completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        listener.start(queue: .global())
        return listener
    }
}
