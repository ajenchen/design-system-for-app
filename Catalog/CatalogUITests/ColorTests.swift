import SpecRecorderTesting
import XCTest

/// Whether the colours of ours are strong enough while the person has Increase Contrast turned on, and whether a filter
/// that is off is seen as a button.
///
///     Record now: color-contrast
///     Record now: filterbar-editor on iphone ipad duo
@MainActor
final class ColorTests: XCTestCase {
    func testIncreasedContrastIsEnough() throws {
        try skipUnlessWanted("color-contrast", in: "Color")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("color-contrast-measured", scene: "Color/hues")
        for look in [ScreenRecorder.Look.standard, .dark] {
            try recorder.restart(look, scene: "Color/hues")
            // Each word is there twice: as usual, and while the contrast is increased.
            let all = try words(in: recorder.app)
            let tags = Dictionary(grouping: all.filter { $0.hidden == nil }, by: \.label).filter { $0.value.count == 2 }
            let found = all.map { "\($0.label): \($0.hidden ?? "readable")" }.joined(separator: "\n")
            XCTAssertGreaterThanOrEqual(tags.count, 10, "\(look): the words of the tags are not there twice\n\(found)")
            for words in tags.values { assertIsEnough(words[1], look) }
            // Otherwise nothing would have to change, or this does not see it.
            let isWeak = tags.isEmpty || tags.values.contains { $0[0].contrast < enough }
            XCTAssertTrue(isWeak, "\(look): every colour is strong as usual")

            try recorder.restart(look, scene: "Color/contrast")
            let messages = ["押金已退回", "只剩最後一天", "請先歸還再借", "週六開放取件"]
            let shown = try words(in: recorder.app).filter { messages.contains($0.label) }
            XCTAssertEqual(shown.count, messages.count, "\(look): there are only \(shown.map(\.label))")
            for words in shown { assertIsEnough(words, look) }
        }
    }

    /// Otherwise nobody sees that it can be tapped. In the first column of an iPad and of an open iPhone Duo, and in the
    /// dark, the ground behind it is another one.
    func testFilterThatIsOffHasAGround() throws {
        try skipUnlessWanted("filterbar-editor", in: "FilterBar", devices: ["ipad", "duo"])
        continueAfterFailure = true
        let recorder = try ScreenRecorder("filterbar-editor-ground", scene: "FilterBar/editor")
        for look in [ScreenRecorder.Look.standard, .dark] {
            try recorder.restart(look)
            for name in ["過濾條件", "地點", "一週以上"] {
                let filter = recorder.app.descendants(matching: .any)[name].firstMatch
                XCTAssertTrue(filter.waitForExistence(timeout: 10), name)
                let start = CGRect(x: filter.frame.minX - 4, y: filter.frame.midY - 2, width: 10, height: 4)
                XCTAssertGreaterThan(try Picture(recorder).contrast(in: start), 1.1, "\(name), \(look)")
            }
        }
    }

    func testTrialInTheDark() throws {
        try skipUnlessWanted("filterbar-trial", in: "FilterBar", devices: ["duo"])
        let recorder = try ScreenRecorder("filterbar-trial-dark", scene: "FilterBar/trial")
        try recorder.restart(.dark)
        try recorder.shoot("dark")
        try recorder.finish()
    }

    private struct Words {
        let label: String
        let contrast: CGFloat
        /// Why nobody can read them there. Then the contrast is that of something else, and says nothing about their
        /// colour.
        let hidden: String?
    }

    private func assertIsEnough(_ words: Words, _ look: ScreenRecorder.Look) {
        if let hidden = words.hidden { return XCTFail("\(look): the words 「\(words.label)」 are not there: \(hidden)") }
        print("CONTRAST \(look) \(words.label): \(words.contrast)")
        XCTAssertGreaterThanOrEqual(words.contrast, enough, "\(look): \(words.label)")
    }

    /// https://developer.apple.com/design/human-interface-guidelines/accessibility says 4.5:1. The rest is what a pixel
    /// loses by rounding.
    private let enough: CGFloat = 4.4

    /// What is beside something or below it comes after it.
    private func words(in app: XCUIApplication) throws -> [Words] {
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 10))
        pause(1.5)
        let picture = try Picture(app.screenshot().image, width: app.window.frame.width)
        let screen = app.window.frame, bar = app.navigationBars.firstMatch.frame
        // A row and a tag are texts as well, with the same words as the letters in them. The letters are the smallest.
        let texts = try app.staticTexts.allElementsBoundByIndex.map { try $0.snapshot() }
            .sorted { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        var letters: [any XCUIElementSnapshot] = []
        for text in texts {
            let isAround = letters.contains { $0.label == text.label && text.frame.contains($0.frame) }
            if !isAround { letters.append(text) }
        }
        return letters
            .sorted { $0.frame.minX + $0.frame.minY < $1.frame.minX + $1.frame.minY }
            .map { text in
                let contrast = picture.contrast(in: text.frame)
                let hidden: String? = if !screen.contains(text.frame) {
                    "\(text.frame) is outside of the screen"
                } else if text.frame.minY < bar.maxY {
                    "\(text.frame) is behind the title bar, which ends at \(bar.maxY)"
                } else if contrast < 1.3 {
                    // No colour of a text is that near to its ground. What a bar lets through of the words behind it is 1.1.
                    "nothing can be read at \(text.frame)"
                } else {
                    nil
                }
                return Words(label: text.label, contrast: contrast, hidden: hidden)
            }
    }
}
