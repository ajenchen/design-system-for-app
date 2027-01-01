import XCTest

/// The clear button of iOS itself, in Contacts, and a link in a note of Reminders. TextField and RichText do the same,
/// and their specifications name these tests. The simulator has no Notes, and the page with the settings of Messages
/// stays empty there.
///
///     Record now: system-screens-clear-button,system-screens-links
@MainActor
final class TextInAppsTests: XCTestCase {
    /// The clear button is there while somebody types and there is something to clear.
    func testClearButtonInContacts() throws {
        let contacts = try SystemApp("clear-button", "com.apple.MobileAddressBook")
        contacts.open()
        contacts.tap("加入", "新增聯絡人", "新增", "add")
        let clear = contacts.app.buttons["清除文字"].firstMatch
        XCTAssertFalse(clear.exists)
        contacts.write("小禾", in: "名字")
        contacts.shoot("typing")
        XCTAssertTrue(clear.exists)
        clear.tap()
        contacts.pause(1)
        XCTAssertFalse(clear.exists)
        contacts.write("小禾", in: "名字")
        contacts.write("木", in: "公司", "Company")
        contacts.shoot("next-field")
        print("recorded system-screens-clear-button")
    }

    /// A note is written where it stands, as our formatted text is. While nobody writes, a finger that stays on its
    /// link brings the menu of the link, and a tap opens it.
    func testLinkInReminders() throws {
        let reminders = try SystemApp.start("links", "reminders", self), app = reminders.app
        reminders.tap("新增提醒事項", "新的提醒事項")
        reminders.type("借投影機")
        reminders.write("https://example.com/questions 這裡有說明", in: "加入附註", "附註", "新增附註")
        reminders.tap("完成", isNeeded: false)
        reminders.pause(2)
        reminders.shoot("list")
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let link = app.links.matching(NSPredicate(format: "label BEGINSWITH 'https://example.com'")).firstMatch
        /// A place on the link or behind it, as for a finger.
        func place(behind: Bool = false) -> XCUICoordinate {
            // Opened anew, the app may show all its lists.
            if !link.exists { reminders.tap("提醒事項", "Reminders", isNeeded: false) }
            XCTAssertTrue(link.waitForExistence(timeout: 10), app.debugDescription)
            let x = behind ? link.frame.maxX + 40 : link.frame.midX
            return app.window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: link.frame.midY))
        }
        place().press(forDuration: 1.5)
        reminders.pause(2)
        reminders.shoot("press", isQuestion: true)
        for isWriting in [false, true] {
            reminders.open()
            if isWriting {
                place(behind: true).tap()
                reminders.pause(2)
                print("LINK Reminders: somebody writes: \(app.keyboards.firstMatch.exists)")
                reminders.shoot("writing")
                place().press(forDuration: 1.5)
                reminders.pause(2)
                reminders.shoot("writing-press", isQuestion: true)
                // Beside the menu.
                app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.12)).tap()
                reminders.pause(1)
            }
            place().tap()
            let opens = safari.wait(for: .runningForeground, timeout: 10)
            print("LINK Reminders: a tap opens Safari: \(opens), while somebody writes: \(isWriting)")
            reminders.shootAtOnce(isWriting ? "writing-tap" : "tap", count: 1)
        }
        print("recorded system-screens-links")
    }
}
