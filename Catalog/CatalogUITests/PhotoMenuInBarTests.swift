import SpecRecorderTesting
import XCTest

/// The menu for photos beside the field for a comment. The page once stood still as soon as it opened: iOS laid out the
/// menu again and again.
@MainActor
final class PhotoMenuInBarTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testPageWithPhotoMenuInTheBarAnswers() throws {
        let isWanted = try ScreenRecorder.isWanted("photospicker-message", in: "PhotosPicker")
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("photospicker-message-test", scene: "PhotosPicker/message")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look != .standard { try recorder.restart(look) }
            RunLoop.current.run(until: .now + 10)
            // A page that stands still never answers this, and the recorder ends the app after a minute.
            recorder.app.buttons["加入照片"].tap()
            XCTAssertTrue(recorder.app.buttons["選擇照片"].waitForExistence(timeout: 10), look.rawValue)
        }
    }
}
