import SpecRecorderTesting
import XCTest

/// Temporary: what iOS shows while somebody holds the words above the tabs, with the largest text.
@MainActor
final class WordsHeldTests: XCTestCase {
    private var isHeld = false

    func testHeldWords() throws {
        let name = "tabbar-accessory-held"
        continueAfterFailure = true
        try XCTSkipUnless(ScreenRecorder.isWanted(name), "This run does not record it")
        let recorder = try ScreenRecorder(name, scene: "TabBar/accessory"), app = recorder.app
        // The size that the recorder gives to the window may not be enough for iOS to show them: it may ask for the setting.
        let arguments = app.launchArguments
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        defer {
            app.launchArguments = arguments
            app.terminate()
        }
        try recorder.restart(.largest)
        let words = app.staticTexts["語音導覽：認識月球"].firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 20), app.debugDescription)
        try recorder.shoot("before")
        hold(words, "words")
        // The names of the tabs iOS shows by itself, so without them in the picture it says nothing about the words.
        hold(app.buttons["課程"].firstMatch, "tab")
        try recorder.finish()
    }

    /// The picture is taken in the middle of it, if XCTest lets the run loop go on while it holds.
    private func hold(_ element: XCUIElement, _ picture: String) {
        perform(#selector(take(_:)), with: picture, afterDelay: 2)
        isHeld = true
        element.press(forDuration: 5)
        isHeld = false
        pause(3)
    }

    @objc private func take(_ picture: String) {
        print("HELD \(picture): still held \(isHeld)")
        let png = XCUIScreen.main.screenshot().pngRepresentation
        print("HELD \(picture): still held after the picture \(isHeld)")
        guard let folder = ProcessInfo.processInfo.environment["RECORDING_DIR"] else { return }
        do {
            try png.write(to: URL(fileURLWithPath: folder).appending(path: "tabbar-accessory-held/held-\(picture).png"))
        } catch {
            XCTFail("\(picture): \(error)")
        }
    }
}
