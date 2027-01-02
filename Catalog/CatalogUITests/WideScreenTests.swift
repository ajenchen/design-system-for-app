import XCTest

/// Contacts page by page on iPad and iPhone Duo, to hold our pages with columns beside them. Every page begins anew, so
/// one that is missing does not end the others.
///
///     Record now: system-screens-wide-contacts on ipad duo duo-folded
@MainActor
final class WideScreenTests: XCTestCase {
    private static let sidebar = ["顯示側邊欄", "切換側邊欄", "ToggleSidebar", "Show Sidebar"]

    func testContacts() throws {
        let contacts = try SystemApp.start("wide-contacts", "MobileAddressBook", self)
        let add = ["加入", "新增聯絡人", "新增", "add"]
        let kate = ["Kate Bell, Creative Consulting", "Kate Bell"]
        contacts.shoot("root", alsoTurned: true)
        // Not from the first page: that one has the lists, and the app opens the one with everybody.
        contacts.open()
        if contacts.tapBelow(kate) { contacts.shoot("card", alsoTurned: true) }
        if contacts.tap("編輯") { contacts.shoot("edit", alsoTurned: true) }
        if contacts.tapBelow("刪除聯絡人") { contacts.shoot("delete", isQuestion: true) }
        contacts.open()
        if contacts.tap(add) { contacts.shoot("new", alsoTurned: true) }
        contacts.write("陳", in: "姓氏", "Last name")
        contacts.tap("取消", "關閉")
        contacts.shoot("discard", isQuestion: true)
        contacts.open()
        contacts.write("a", in: "搜尋")
        contacts.shoot("search", alsoTurned: true)
        contacts.type("zzz")
        contacts.shoot("search-nothing")
        contacts.open()
        if !contacts.tap(Self.sidebar, isNeeded: false) { contacts.toFirstPage() }
        contacts.shoot("lists")
        // Whether the column that lies over the page closes by itself when something in it is chosen.
        if contacts.tap("Friends", isNeeded: false) { contacts.shoot("list-chosen") }
        if contacts.device == "ipad" {
            contacts.open()
            XCUIDevice.shared.orientation = .landscapeLeft
            contacts.pause(2)
            contacts.tap(Self.sidebar, isNeeded: false)
            contacts.shoot("lists-turned")
            if contacts.tap("Friends", isNeeded: false) { contacts.shoot("list-chosen-turned") }
            XCUIDevice.shared.orientation = .portrait
        }
        print("recorded system-screens-wide-contacts")
    }
}
