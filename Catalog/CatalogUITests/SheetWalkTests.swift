import SpecRecorderTesting
import XCTest

/// What Contacts of iOS does when somebody pulls down a sheet with something new in it.
///
///     Record now: system-screens-pulled
@MainActor
final class SheetWalkTests: XCTestCase {
    func testContacts() throws {
        let contacts = try SystemApp.start("pulled", "MobileAddressBook", self)
        contacts.tap("加入", "新增聯絡人", "新增", "add")
        contacts.write("陳", in: "姓氏", "Last name")
        contacts.shoot("contacts-0")
        // Twice, because the first time may only put the keyboard away.
        for time in 1...2 {
            contacts.pullDown()
            contacts.shoot("contacts-\(time)", isQuestion: true)
        }
        print("recorded system-screens-pulled")
    }
}
