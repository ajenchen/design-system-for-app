import XCTest

/// What the apps of iOS show in a search that starts for the second time: none lists what was searched before.
///
///     Record now: system-screens-recent-search on iphone
///     Record now: system-screens-recent-search-reminders on ipad duo
@MainActor
final class RecentSearchTests: XCTestCase {
    func testSettings() throws { try searchTwice(in: "Preferences", "settings", for: "顯示") }
    func testFiles() throws { try searchTwice(in: "DocumentsApp", "files", for: "照片") }
    func testMaps() throws { try searchTwice(in: "Maps", "maps", for: "Apple Park") }
    func testPhotos() throws { try searchTwice(in: "mobileslideshow", "photos", for: "瀑布") }
    func testContacts() throws { try searchTwice(in: "MobileAddressBook", "contacts", for: "Kate") }
    func testReminders() throws { try searchTwice(in: "reminders", "reminders", for: "木工") }
    func testCalendar() throws { try searchTwice(in: "mobilecal", "calendar", for: "工作坊") }
    func testMessages() throws { try searchTwice(in: "MobileSMS", "messages", for: "Kate") }

    private func searchTwice(in bundle: String, _ page: String, for text: String) throws {
        let system = try SystemApp.start("recent-search", bundle, self, parts: [page])
        search(for: text, in: system)
        // Photos says what is new when its search is already open.
        if system.tap("繼續", isNeeded: false) {
            system.open()
            search(for: text, in: system)
        }
        system.shoot("\(page)-found")
        // An app keeps a search only after somebody used it.
        let first = system.app.cells.element(boundBy: 0)
        if first.exists, first.isHittable { first.tap() }
        system.pause(2)
        system.open()
        startSearch(in: system)
        system.pause(1)
        system.shoot(page)
        print("recorded system-screens-recent-search \(page)")
    }

    private func search(for text: String, in system: SystemApp) {
        startSearch(in: system)
        system.type(text + "\n")
        system.pause(3)
    }

    private func startSearch(in system: SystemApp) {
        let field = system.app.searchFields.firstMatch
        if !field.exists || !field.isHittable { system.tap("搜尋") }
        if field.waitForExistence(timeout: 3), field.isHittable, !system.app.keyboards.firstMatch.exists { field.tap() }
        system.pause(1)
    }
}
