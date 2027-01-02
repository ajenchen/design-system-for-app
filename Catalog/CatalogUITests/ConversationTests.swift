import SpecRecorderTesting
import XCTest

/// A conversation in Messages of iOS: the field that grows with its text, the button to send, and a photo that is about
/// to be sent. `CommentComposer` and `AttachmentThumbnail` follow it. In the simulator every message arrives, so what
/// Messages shows when one does not is not here.
///
///     Record now: system-screens-conversation on iphone ipad duo
@MainActor
final class ConversationTests: XCTestCase {
    private static let send = ["傳送", "sendButton", "Send"]

    func testConversation() throws {
        let messages = try SystemApp("conversation", "com.apple.MobileSMS")
        continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("The apps of iOS may look different", options: options)
        messages.open()
        start(messages)
        messages.shoot("empty")
        // The keyboard follows a finger that goes down over it.
        let end = messages.app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        messages.app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            .press(forDuration: 0.05, thenDragTo: end)
        messages.pause(1)
        messages.shoot("rest")
        XCUIDevice.shared.orientation = .landscapeLeft
        messages.pause(2)
        messages.shoot("rest-sideways")
        XCUIDevice.shared.orientation = .portrait
        messages.pause(2)
        var lines = 1
        write("明天", messages)
        messages.shoot("lines-1")
        for more in [1, 1, 1, 2, 4, 6, 14] {
            messages.type(String(repeating: "\n梯子放在門口", count: more))
            lines += more
            messages.shoot("lines-\(lines)")
        }
        tap(Self.send, messages)
        messages.pause(2)
        messages.shoot("sent")
        messages.row("梯子放在門口")?.press(forDuration: 1.2)
        messages.pause(1)
        messages.shoot("menu")
        messages.app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.7)).tap()
        messages.pause(1)
        // On a phone that opens the message with its answers. Without an account for iMessage it may not.
        messages.row("梯子放在門口")?.swipeRight()
        messages.pause(2)
        messages.shoot("swiped")
        messages.tap("關閉", "關閉回覆", "Close", isNeeded: false)
        // On an iPhone the answers lead back to the conversations.
        start(messages)
        photo(messages)
        messages.open(largest: true)
        start(messages)
        write("明天", messages)
        messages.shoot("lines-1-largest")
        messages.type(String(repeating: "\n梯子放在門口", count: 5))
        messages.shoot("lines-6-largest")
        print("recorded system-screens-conversation")
    }

    /// The simulator has two conversations. It has no button for a new one.
    private func start(_ messages: SystemApp) {
        guard field(messages) == nil else { return }
        messages.app.cells.firstMatch.tap()
        messages.pause(2)
    }

    /// Not the field for searching, which has a type of its own.
    private func field(_ messages: SystemApp) -> XCUIElement? {
        for query in [messages.app.textViews, messages.app.textFields] {
            if let field = query.allElementsBoundByIndex.last(where: \.isHittable) { return field }
        }
        return nil
    }

    private func write(_ text: String, _ messages: SystemApp) {
        guard let field = field(messages) else { return messages.shoot("without-field") }
        field.tap()
        messages.pause(0.5)
        messages.type(text)
    }

    private func tap(_ names: [String], _ messages: SystemApp) {
        _ = names.first { messages.tap($0, isNeeded: false) }
    }

    /// The photos are in a process of their own, and have a name for machines or one for people.
    private func photo(_ messages: SystemApp) {
        messages.tap("加號", "加入", "entryViewPlusButton", "Add")
        messages.shoot("plus")
        messages.tap("照片", "Photos")
        let photo = messages.app.images.matching(
            NSPredicate(format: "identifier == %@ OR label BEGINSWITH %@", "PXGGridLayout-Info", "照片")
        ).firstMatch
        guard photo.waitForExistence(timeout: 60) else { return messages.shoot("without-photos") }
        // It has photos early, but no answers for them.
        messages.pause(30)
        photo.tap()
        messages.pause(2)
        messages.shoot("photos")
        messages.tap("完成", "加入", "Done", "Add", "關閉", isNeeded: false)
        // On a wide screen the photos are in a popover, and its button has no name here. A tap beside it closes it.
        if messages.app.otherElements["PopoverDismissRegion"].exists {
            messages.app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).tap()
            messages.pause(1.5)
        }
        messages.shoot("photo")
        write("這把梯子", messages)
        messages.shoot("photo-text")
    }
}
