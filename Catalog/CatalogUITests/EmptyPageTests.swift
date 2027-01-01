import XCTest

/// Pages of iOS without content that offer the next step. `ContentState` is compared with them.
@MainActor
final class EmptyPageTests: XCTestCase {
    /// Contacts without a single one. It deletes them all, so nobody gets it by asking for `system-screens`.
    ///
    ///     Record now: system-screens-contacts-none on iphone
    func testNoContacts() throws {
        let asked = ProcessInfo.processInfo.environment["RECORDING_ONLY"] ?? ""
        try XCTSkipUnless(asked.contains("system-screens-contacts-none"), "It deletes every contact")
        let contacts = try SystemApp.start("contacts-none", "MobileAddressBook", self)
        let photos = contacts.app.buttons.matching(NSPredicate(format: "label ENDSWITH '的聯絡人照片'"))
        for _ in 0..<12 where photos.firstMatch.exists {
            photos.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .withOffset(CGVector(dx: 120, dy: 0)).press(forDuration: 1.2)
            contacts.pause(1)
            guard contacts.tap("刪除聯絡人") else { break }
            contacts.tap("刪除聯絡人", "刪除", isNeeded: false)
        }
        shootAllLooks(of: contacts) {}
        print("recorded system-screens-contacts-none")
    }

    /// The tab for automations in Shortcuts, before anybody made one.
    func testShortcutsWithoutAutomation() throws {
        let shortcuts = try SystemApp.start("shortcuts-empty", "shortcuts", self)
        shortcuts.toFirstPage()
        shortcuts.tap("自動化", "Automation")
        shootAllLooks(of: shortcuts) {
            shortcuts.toFirstPage()
            shortcuts.tap("自動化", "Automation")
        }
        print("recorded system-screens-shortcuts-empty")
    }

    /// - Parameter reach: The way to the page, after the app was opened again.
    private func shootAllLooks(of system: SystemApp, _ reach: () -> Void) {
        system.shoot("page")
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = .light }
        XCUIDevice.shared.appearance = .dark
        system.pause(1)
        system.shoot("page-dark")
        XCUIDevice.shared.appearance = .light
        system.open(largest: true)
        reach()
        system.shoot("page-largest")
    }
}
