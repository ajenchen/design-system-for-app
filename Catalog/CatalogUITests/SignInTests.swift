import SpecRecorderTesting
import XCTest

@MainActor
final class SignInTests: XCTestCase {
    /// Apple asks: "Make a Sign in with Apple button no smaller than other sign-in buttons". The words of the other
    /// button need more than one line then.
    ///
    ///     Record now: signin-ways on iphone ipad duo
    func testAppleButtonIsAsLargeAtTheLargestText() throws {
        try skipUnlessWanted("signin-ways", in: "SignIn", devices: ["ipad", "duo"])
        let recorder = try ScreenRecorder("signin-ways-largest", scene: "SignIn/ways")
        try recorder.restart(.largest)
        let buttons = recorder.app.buttons
        let (apple, other) = (buttons["使用Apple登入"].firstMatch, buttons["使用電子郵件登入"].firstMatch)
        XCTAssertTrue(apple.waitForExistence(timeout: 20) && other.exists, recorder.app.debugDescription)
        XCTAssertEqual(apple.frame.width, other.frame.width, accuracy: 0.7)
        XCTAssertEqual(apple.frame.height, other.frame.height, accuracy: 0.7)
    }

    /// Both pages are opened to write one field. iOS offers the code above the keyboard, so it has to be there again
    /// after a wrong code and after a new one. Who closed it on the first page finds it closed there.
    ///
    ///     Record now: signin-code on iphone
    func testWritingGoesOnWhereItIsNeeded() throws {
        try skipUnlessWanted("signin-code", in: "SignIn")
        let app = try ScreenRecorder("signin-code-test", scene: "SignIn/ways").app
        let (email, code) = ("電子郵件", "6位數驗證碼")
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(app.buttons["使用電子郵件登入"].waitForExistence(timeout: 20), app.debugDescription)
        app.buttons["使用電子郵件登入"].tap()
        XCTAssertTrue(canWrite(in: email, of: app), app.debugDescription)
        app.typeText("\n")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "The return key closes it")
        app.buttons["傳送驗證碼"].tap()
        XCTAssertTrue(canWrite(in: code, of: app), app.debugDescription)
        app.typeText("481920")
        app.buttons["登入"].tap()
        XCTAssertTrue(canWrite(in: code, of: app), "After a wrong code\n\(app.debugDescription)")
        app.buttons["傳送新的驗證碼"].tap()
        XCTAssertTrue(canWrite(in: code, of: app), "After a new code\n\(app.debugDescription)")
        app.back.tap()
        XCTAssertTrue(app.textFields[email].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(keyboard.waitForExistence(timeout: 3), "It was closed before")
        // A wrong code, and then another one from the page before.
        app.buttons["傳送驗證碼"].tap()
        XCTAssertTrue(canWrite(in: code, of: app), app.debugDescription)
        app.typeText("481920")
        app.buttons["登入"].tap()
        let wrong = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '驗證碼不正確'")).firstMatch
        XCTAssertTrue(wrong.waitForExistence(timeout: 10), app.debugDescription)
        app.back.tap()
        app.buttons["傳送驗證碼"].tap()
        XCTAssertTrue(canWrite(in: code, of: app), app.debugDescription)
        XCTAssertFalse(wrong.exists, "It was about the code before")
        XCTAssertNotEqual(app.textFields[code].value as? String, "481920", "So was what was written")
    }

    /// Without a tap.
    private func canWrite(in field: String, of app: XCUIApplication) -> Bool {
        app.textFields.matching(NSPredicate(format: "label == %@ AND hasKeyboardFocus == true", field)).firstMatch
            .waitForExistence(timeout: 10)
    }
}
