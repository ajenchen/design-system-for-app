import SpecRecorderTesting
import XCTest

/// Apple asks: "Make a Sign in with Apple button no smaller than other sign-in buttons".
///
///     Record now: signin-ways on iphone ipad duo
@MainActor
final class SignInTests: XCTestCase {
    /// The words of the other button need more than one line then.
    func testAppleButtonIsAsLargeAtTheLargestText() throws {
        let isWanted = try ScreenRecorder.isWanted("signin-ways", in: "SignIn", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("signin-ways-largest", scene: "SignIn/ways")
        try recorder.restart(.largest)
        let buttons = recorder.app.buttons
        let (apple, other) = (buttons["使用Apple登入"].firstMatch, buttons["使用電子郵件登入"].firstMatch)
        XCTAssertTrue(apple.waitForExistence(timeout: 20) && other.exists, recorder.app.debugDescription)
        XCTAssertEqual(apple.frame.width, other.frame.width, accuracy: 0.7)
        XCTAssertEqual(apple.frame.height, other.frame.height, accuracy: 0.7)
    }
}
