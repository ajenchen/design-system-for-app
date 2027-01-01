import SpecRecorderTesting
import XCTest

/// People in Contacts and Messages of iOS: the circle of a person, the rounded square of a company, and names that iOS
/// does not shorten. `Avatar` follows them.
@MainActor
final class PeopleScreenTests: XCTestCase {
    private struct Entry {
        var family = ""
        var given = ""
        var company = ""
    }

    private static let entries = [
        Entry(family: "陳", given: "小明"), Entry(given: "小禾"), Entry(given: "木工阿澄"), Entry(company: "東館櫃台"),
    ]
    /// Names that are longer than a row, with a second line and alone: does Contacts cut them or wrap them?
    private static let long = [
        Entry(family: "Montgomery-Featherstonehaugh", given: "Alexandria Maximiliana", company: "東館木工坊和屋頂菜園的週六志工"),
        Entry(family: "Wolfhausen-Bergerdorffstein", given: "Bartholomew Christopher"),
    ]

    private func add(_ entry: Entry, to contacts: SystemApp) {
        guard contacts.tap("加入", "新增聯絡人", "新增", "add") else { return }
        if !entry.family.isEmpty { contacts.write(entry.family, in: "姓氏", "Last name") }
        if !entry.given.isEmpty { contacts.write(entry.given, in: "名字", "First name") }
        if !entry.company.isEmpty { contacts.write(entry.company, in: "公司", "Company") }
        contacts.tap("完成", "儲存")
        contacts.back()
    }

    func testPeople() throws {
        let contacts = try SystemApp("people", "com.apple.MobileAddressBook")
        continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("The apps of iOS may look different", options: options)
        contacts.open()
        for entry in Self.entries { add(entry, to: contacts) }
        contacts.open()
        contacts.shoot("contacts")
        contacts.app.window.swipeUp()
        contacts.pause(1)
        contacts.shoot("contacts-below")
        contacts.open(largest: true)
        contacts.app.window.swipeUp()
        contacts.pause(1)
        contacts.shoot("contacts-below-largest")

        let messages = try SystemApp("people", "com.apple.MobileSMS")
        messages.open()
        messages.shoot("messages")
        messages.open(largest: true)
        messages.shoot("messages-largest")

        contacts.open()
        for entry in Self.long { add(entry, to: contacts) }
        contacts.open()
        contacts.shoot("contacts-long")

        // The walks after this one find the phone light again.
        addTeardownBlock { @MainActor in _ = try? self.turnPhone(isDark: false) }
        if try turnPhone(isDark: true) {
            contacts.open()
            contacts.shoot("contacts-dark")
        }
        print("recorded system-screens-people")
    }

    /// As a person does it: `XCUIDevice.shared.appearance` changes nothing in the simulators. Says whether the phone has
    /// followed, because a light picture must not be called dark.
    private func turnPhone(isDark: Bool) throws -> Bool {
        let settings = try SystemApp("people", "com.apple.Preferences")
        for _ in 0..<3 {
            settings.open()
            settings.toFirstPage()
            guard settings.tapBelow("外觀") else { continue }
            let look = NSPredicate(format: "label ENDSWITH %@", isDark ? "深色" : "淺色")
            settings.app.buttons.matching(look).firstMatch.tap()
            settings.pause(2)
            let window = settings.app.window.frame
            let picture = try Picture(XCUIScreen.main.screenshot().image, width: window.width)
            // The page beside its cards.
            if picture.isDark(in: CGRect(x: 0, y: window.midY, width: 12, height: 40)) == isDark { return true }
        }
        print("SYSTEM people: the phone stays \(isDark ? "light" : "dark")")
        return false
    }

    /// The page where an app lets people choose several contacts. Those without a mail address cannot be chosen.
    func testChoosingContacts() throws {
        try skipUnlessWanted("peoplepicker-ios", in: "PeoplePicker")
        let recorder = try ScreenRecorder("peoplepicker-ios-chosen", scene: "PeoplePicker/ios")
        for (look, name) in [(ScreenRecorder.Look.standard, "standard"), (.dark, "dark"), (.largest, "largest")] {
            if look != .standard { try recorder.restart(look) }
            let people = recorder.app.cells
            XCTAssertTrue(people.firstMatch.waitForExistence(timeout: 20), recorder.app.debugDescription)
            for index in 0..<4 where people.element(boundBy: index).isHittable { people.element(boundBy: index).tap() }
            try recorder.shoot(name)
        }
        try recorder.finish()
    }

    /// Where the page of iOS to choose photos says how many are possible, and what is left when they are chosen.
    func testChoosingPhotos() throws {
        try skipUnlessWanted("peoplepicker-ios", in: "PeoplePicker")
        PhotoLibrary.fill()
        let recorder = try ScreenRecorder("peoplepicker-ios-photos", scene: "PhotosPicker/menu")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look == .largest { try recorder.restart(.largest) }
            for name in ["加入照片", "選擇照片"] {
                let button = recorder.app.buttons[name].firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 10), "There is no button \(name)")
                button.tap()
            }
            let photos = PhotoLibrary.choices(in: recorder.app)
            let shots = look == .largest ? ["largest": 0..<2] : ["none": 0..<0, "two": 0..<2, "full": 2..<5]
            for (shot, chosen) in shots.sorted(by: { $0.value.upperBound < $1.value.upperBound }) {
                for index in chosen { photos.element(boundBy: index).tap() }
                try recorder.shoot(shot)
            }
        }
        try recorder.finish()
    }
}
