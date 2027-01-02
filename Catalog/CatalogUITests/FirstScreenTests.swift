import SpecRecorderTesting
import XCTest

/// The page with which an app of iOS begins, 「歡迎使用⋯」 or 「⋯的新功能」, for the measures of Welcome. In front of
/// the walks through these apps, because iOS shows it only until somebody taps 「繼續」.
///
///     Record now: system-screens-welcome on iphone ipad duo
///     Record now: system-screens-permission on iphone ipad duo
@MainActor
final class FirstScreenTests: XCTestCase {
    func testWelcome() throws {
        for (page, bundle) in [
            ("reminders", "reminders"), ("calendar", "mobilecal"), ("shortcuts", "shortcuts"), ("fitness", "Fitness"),
            ("news", "news"), ("notes", "mobilenotes"), ("freeform", "freeform"), ("journal", "journal"),
        ] {
            let system = try SystemApp("welcome", "com.apple." + bundle)
            continueAfterFailure = true
            // Not every simulator has every app. That is no reason to stop.
            let options = XCTExpectedFailure.Options()
            options.isStrict = false
            XCTExpectFailure("\(page) may be missing", options: options) {
                system.open(leavesWelcome: false)
                guard system.app.state == .runningForeground else { return }
                system.shoot(page)
                system.open(largest: true, leavesWelcome: false)
                system.shoot("\(page)-largest")
                for _ in 0..<8 where !system.app.buttons["繼續"].isHittable { system.app.window.swipeUp() }
                system.pause(1)
                system.shoot("\(page)-largest-end")
                guard ["reminders", "calendar", "news"].contains(page) else { return system.app.terminate() }
                // From which size on the button is the end of the page, and how text fades out above it.
                for (name, size) in [("xxxl", "XXXL"), ("ax1", "AccessibilityM")] {
                    system.app.terminate()
                    system.app.launchArguments = [
                        "-AppleLanguages", "(zh-Hant-TW)", "-AppleLocale", "zh_TW",
                        "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + size,
                    ]
                    system.app.launch()
                    system.pause(4)
                    system.shoot("\(page)-\(name)")
                }
                system.app.terminate()
            }
        }
        print("recorded system-screens-welcome")
    }

    /// The page of Reminders before iOS asks for notifications, `system-screens-permission`. After `testWelcome`, whose
    /// page it leaves. Nobody taps 「繼續」 here, because then it does not come again. Not every date brings it, also when
    /// nobody has answered it yet, so there are several reminders: by turns one that is saved already and one that is not.
    func testWhyNotifications() throws {
        let reminders = try SystemApp("permission", "com.apple.reminders")
        continueAfterFailure = true
        reminders.open()
        // Trial: the page at the largest text is measured on an iPhone only.
        let isAlsoLargest = reminders.device == "iphone"
        for (page, isLargest) in [("notifications-largest", true), ("notifications", false)] where isAlsoLargest || !isLargest {
            var isThere = false
            for number in 1...6 where !isThere {
                reminders.open(largest: isLargest)
                // Short: at the largest text a second line puts the notes under the finger, and those do not scroll the page.
                let title = "\(isLargest ? "還投影機" : "還相機")\(number)"
                isThere = asks(reminders, afterDating: title, isSaved: !number.isMultiple(of: 2))
                if !isThere { print("SYSTEM permission: no page after \(title)") }
            }
            // Nobody should take another page for this one.
            guard isThere else {
                reminders.shoot("without-\(page)")
                continue
            }
            reminders.pause(1)
            reminders.shoot(page)
            for _ in 0..<8 where !reminders.app.buttons["繼續"].isHittable { reminders.app.window.swipeUp() }
            reminders.pause(1)
            reminders.shoot("\(page)-end")
        }
        print("recorded system-screens-permission")
    }

    private func asks(_ reminders: SystemApp, afterDating title: String, isSaved: Bool) -> Bool {
        reminders.tap("新增提醒事項", "新的提醒事項")
        // On an open iPhone Duo the keyboard sometimes comes without the line of the new reminder. Only the next start of the
        // app helps, and typing would end the test.
        let hasFocus = NSPredicate(format: "hasKeyboardFocus == true")
        guard reminders.app.descendants(matching: .any).matching(hasFocus).firstMatch.waitForExistence(timeout: 5) else {
            return false
        }
        reminders.type(title)
        // On an iPhone the page of a new reminder has the switches itself, and a saved one is in a list that is not open.
        if isSaved, reminders.device != "iphone" {
            reminders.tap("完成", isNeeded: false)
            guard let row = reminders.row(title) else { return false }
            row.tap()
            reminders.pause(1)
        }
        reminders.tap("編輯詳細資訊", "詳細資訊", "資訊", isNeeded: false)
        return ["日期", "時間"].contains { name in
            reminders.switchOn(name)
            return reminders.app.buttons["繼續"].waitForExistence(timeout: 6)
        }
    }

    /// Where iOS itself asks somebody to sign in.
    func testSignIn() throws {
        let settings = try SystemApp("signin", "com.apple.Preferences")
        continueAfterFailure = true
        settings.open()
        settings.shoot("settings")
        for name in ["Apple帳號", "Apple Account", "登入", "Sign in"] {
            guard let row = settings.row(name) else { continue }
            row.tap()
            settings.pause(4)
            break
        }
        settings.shoot("account")
        print("recorded system-screens-signin")
    }
}
