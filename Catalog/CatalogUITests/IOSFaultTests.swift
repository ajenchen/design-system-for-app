import SpecRecorderTesting
import XCTest

/// What is wrong in iOS and no picture can show.
@MainActor
final class IOSFaultTests: XCTestCase {
    /// `Slider` with `enabledBounds` ends the app. When Apple has repaired it, the expected failure does not come and
    /// this test fails: then the warning in Slider.spec.md goes.
    func testSliderWithBounds() throws {
        try XCTSkipUnless(
            ScreenRecorder.isWanted("iosfaults-slider-bounds", in: "IOSFaults"), "This run does not record it"
        )
        let recorder = try ScreenRecorder("iosfaults-slider-bounds-test", scene: "IOSFaults/slider-bounds")
        let button = recorder.app.buttons["只能選到12歲"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTExpectFailure("iOS closes the app")
        button.tap()
        XCTAssertTrue(recorder.app.sliders.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(recorder.app.state, .runningForeground)
    }

    /// Does the button of Apple follow when the phone turns dark while the page is open? Without our `.id` and with it.
    func testAppleButtonInDark() throws {
        let name = "iosfaults-apple-button"
        try XCTSkipUnless(ScreenRecorder.isWanted(name, in: "IOSFaults"), "This run does not record it")
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = .light }
        for page in ["", "-ours"] {
            let recorder = try ScreenRecorder("\(name)\(page)-walk", scene: "IOSFaults/apple-button\(page)")
            recorder.app.buttons["深淺色照手機的"].firstMatch.tap()
            for look in ["light", "dark", "light-again"] {
                XCUIDevice.shared.appearance = look == "dark" ? .dark : .light
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 3))
                try recorder.shoot(look)
            }
            try recorder.finish()
        }
    }
}
