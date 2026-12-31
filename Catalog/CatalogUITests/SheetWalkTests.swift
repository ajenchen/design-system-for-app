import XCTest

/// What Contacts, Calendar and Reminders of iOS do when somebody pulls down a sheet with something new in it.
///
///     Record now: system-screens-pulled
@MainActor
final class SheetWalkTests: XCTestCase {
    func testContacts() throws {
        let contacts = try SystemApp.start("pulled", "MobileAddressBook", self)
        contacts.tap("加入", "新增聯絡人", "新增", "add")
        contacts.write("陳", in: "姓氏", "Last name")
        pullDown(contacts, "contacts")
    }

    func testCalendar() throws {
        let calendar = try SystemApp.start("pulled", "mobilecal", self)
        calendar.tap("加入行程", "新增行程", "加入", "新增", "add-plus-button")
        calendar.write("木工入門", in: "標題")
        pullDown(calendar, "calendar")
    }

    func testReminders() throws {
        let reminders = try SystemApp.start("pulled", "reminders", self)
        reminders.tap("新增提醒事項")
        reminders.shoot("reminders-new")
        reminders.type("帶圍裙")
        pullDown(reminders, "reminders")
    }

    /// Twice, because the first time may only put the keyboard away.
    private func pullDown(_ system: SystemApp, _ name: String) {
        system.shoot("\(name)-0")
        for time in 1...2 {
            system.pullDown()
            system.shoot("\(name)-\(time)", isQuestion: true)
        }
        print("recorded system-screens-pulled")
    }
}
