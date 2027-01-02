import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch: which keyboard Contacts opens for an e-mail address on a phone that writes Chinese.
@MainActor
final class MailTrialTests: XCTestCase {
    func testMailOfIOS() throws {
        let contacts = try SystemApp.start("mail", "MobileAddressBook", self)
        contacts.tap("加入", "新增聯絡人", "新增", "add")
        pause(1)
        contacts.tapBelow("新增電子郵件", "加入電子郵件", "add email")
        pause(3)
        let keyboard = contacts.app.keyboards.firstMatch
        let keys = (keyboard.keys.allElementsBoundByIndex + keyboard.buttons.allElementsBoundByIndex).map(\.label)
        print("TRIAL Contacts, e-mail: \(keyboard.exists) \(keys)")
        contacts.shoot("mail-of-contacts")
        print("recorded system-screens-mail")
    }
}
