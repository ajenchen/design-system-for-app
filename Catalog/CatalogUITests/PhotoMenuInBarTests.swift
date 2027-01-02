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
        try skipUnlessWanted("photospicker-message", in: "PhotosPicker")
        let recorder = try ScreenRecorder("photospicker-message-test", scene: "PhotosPicker/message")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look != .standard { try recorder.restart(look) }
            pause(10)
            // A page that stands still never answers this, and the recorder ends the app after a minute.
            recorder.app.buttons["加入照片"].tap()
            XCTAssertTrue(recorder.app.buttons["選擇照片"].waitForExistence(timeout: 10), look.rawValue)
        }
    }

    /// A space beside a photo is no words: below the photo there is as much room as below the words of the others.
    func testSpaceIsNotSent() throws {
        try skipUnlessWanted("photospicker-message", in: "PhotosPicker")
        PhotoLibrary.fill()
        let app = try ScreenRecorder("photospicker-message-space", scene: "PhotosPicker/message").app
        func roomBelow(_ element: XCUIElement, in row: XCUIElement) -> CGFloat { row.frame.maxY - element.frame.maxY }
        let words = "還有三個。拍一張你的菜苗給我看看。", said = app.staticTexts[words].firstMatch
        XCTAssertTrue(said.waitForExistence(timeout: 10), app.debugDescription)
        let usual = roomBelow(said, in: app.cells.containing(.staticText, identifier: words).firstMatch)

        app.buttons["加入照片"].firstMatch.tap()
        app.buttons["選擇照片"].firstMatch.tap()
        PhotoLibrary.choices(in: app).element(boundBy: 0).tap()
        app.buttons.matching(NSPredicate(format: "label IN {'加入', 'Add', '完成', 'Done'}")).firstMatch.tap()
        let remove = app.buttons["移除照片1"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 30), app.debugDescription)
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        let field = app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN %@", types)).firstMatch
        field.write(" ")
        XCTAssertTrue(becomesTrue { field.value as? String == " " }, "No space was written, so this proves nothing")
        app.buttons["傳送"].firstMatch.tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 5), "Nothing was sent")
        let photo = app.images["照片1"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 5), app.debugDescription)
        pause(1)
        let room = roomBelow(photo, in: app.cells.containing(.image, identifier: "照片1").firstMatch)
        print("BELOW THE PHOTO \(room), below words \(usual)")
        XCTAssertEqual(room, usual, accuracy: 3, "An empty line was sent with it")
    }
}
