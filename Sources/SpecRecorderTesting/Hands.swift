import XCTest

// What a person does without thinking, and what a test gets wrong. In a file of its own: it changes no picture.

@MainActor
public extension XCUIApplication {
    /// The row of a list that says this, also while the list is edited. Only a row that opens something is a button: the
    /// others are cells without a label of their own, so this looks at what stands in them.
    func row(_ words: String) -> XCUIElement {
        cells.containing(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }
}

@MainActor
public extension XCUIElement {
    /// Writes into a field, once the keyboard writes there.
    ///
    /// - Parameter place: Where to tap, instead of the middle: `CGVector(dx: 0.97, dy: 0.97)` goes on at the end of a text.
    func write(_ words: String, at place: CGVector? = nil) {
        startWriting(at: place)
        typeText(words)
    }

    /// Taps a field, or what opens one, until the keyboard is there and writes into it.
    ///
    /// A page that puts the cursor into a field by itself is no reason to leave this out: the accessibility audit after a
    /// picture (`ScreenRecorder.shoot`) takes the keyboard away from it again. It also comes late the first time or on a slow
    /// machine. What is typed without it ends the test.
    @discardableResult
    func startWriting(at place: CGVector? = nil) -> Bool {
        let keyboard = XCUIApplication().keyboards.firstMatch
        let fields: [ElementType] = [.textField, .textView, .secureTextField, .searchField]
        let isField = fields.contains(elementType)
        var isReady: Bool { (!isField || value(forKey: "hasKeyboardFocus") as? Bool == true) && keyboard.exists }
        // Somebody writes here already. A tap would open the menu for pasting.
        if isField, isReady { return true }
        // What opens a field is gone after the first tap.
        for _ in 0..<(isField ? 2 : 1) {
            if let place { coordinate(withNormalizedOffset: place).tap() } else { tap() }
            let end = Date(timeIntervalSinceNow: 20)
            while Date.now < end {
                if isReady { return true }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
            }
        }
        return false
    }
}
