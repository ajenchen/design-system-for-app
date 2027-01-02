import SpecRecorderTesting
import XCTest

/// Temporary: AskTrial.
@MainActor
final class AskTrialTests: XCTestCase {
    func testLocationButton() throws {
        let name = "ask-trial"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, devices: ["ipad", "duo"]), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "Tip/trial-location-plain"), app = recorder.app
        for way in ["plain", "body", "sized", "large", "uikit"] {
            for look in [ScreenRecorder.Look.standard, .largest] {
                try recorder.restart(look, scene: "Tip/trial-location-\(way)")
                let button = app.buttons["目前位置"].firstMatch
                let isThere = button.waitForExistence(timeout: 10)
                print("TRIAL location-\(way), \(look.rawValue): \(isThere ? "\(button.frame)" : "no button, \(app.debugDescription)")")
                try recorder.shoot("location-\(way)-\(look.rawValue)")
            }
        }
        for way in ["address", "username", "keyboard", "ascii"] {
            try recorder.restart(scene: "Tip/trial-mail-\(way)")
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 15)
            pause(2)
            print("TRIAL mail-\(way): \(keys(of: app))")
            try recorder.shoot("mail-\(way)")
        }
        try recorder.finish()
    }

    /// The same field in the app of iOS.
    func testMailOfIOS() throws {
        let contacts = try SystemApp.start("mail", "MobileAddressBook", self)
        contacts.tap("加入", "新增聯絡人", "新增", "add")
        pause(1)
        print("TRIAL Contacts, before: \(keys(of: contacts.app))")
        contacts.tapBelow("加入電子郵件", "加入電子郵件地址", "add email")
        pause(2)
        print("TRIAL Contacts, e-mail: \(keys(of: contacts.app))")
        contacts.shoot("mail-of-contacts")
        print("recorded system-screens-mail")
    }

    private func keys(of app: XCUIApplication) -> [String] {
        let keyboard = app.keyboards.firstMatch
        guard keyboard.exists else { return ["no keyboard"] }
        return (keyboard.keys.allElementsBoundByIndex + keyboard.buttons.allElementsBoundByIndex).map(\.label)
    }
}
