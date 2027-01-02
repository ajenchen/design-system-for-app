import XCTest

/// The clear button of iOS itself, in Contacts. TextField does the same, and its specification names this test.
///
///     Record now: system-screens-clear-button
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
}
