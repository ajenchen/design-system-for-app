import XCTest

/// How a screen gets into its states. In a file of its own, because a change here makes only those recordings out of date
/// that take such a picture. What everything uses belongs into `ScreenRecorder.swift`.
extension ScreenRecorder {
    func enter(_ state: State, typing text: String) throws {
        switch state {
        case .scrolled:
            // Without the speed that would carry it on to the end.
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -170)), withVelocity: .slow,
                thenHoldForDuration: 0.2
            )
        case .end:
            for _ in 0..<8 {
                let before = settledPicture()
                app.swipeUp(velocity: .fast)
                if settledPicture() == before { break }
            }
        case .typing:
            let kinds: [XCUIElement.ElementType] = [.textField, .textView, .secureTextField, .searchField]
            let fields = app.descendants(matching: .any)
                .matching(NSPredicate(format: "elementType IN %@ AND isEnabled == true", kinds.map(\.rawValue)))
            guard fields.firstMatch.waitForExistence(timeout: 5) else { throw Problem(description: "There is no field to type in") }
            let focused = fields.matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
            let field = focused.exists ? focused : fields.firstMatch
            // The first keyboard after the start of a simulator takes long. While it is there, a tap opens the menu for
            // pasting.
            for _ in 0..<2 where !app.keyboards.firstMatch.exists {
                field.tap()
                _ = app.keyboards.firstMatch.waitForExistence(timeout: 15)
            }
            guard app.keyboards.firstMatch.exists else { throw Problem(description: "There is no keyboard") }
            field.typeText(field.elementType == .secureTextField ? String(repeating: "a1", count: 24) : text)
        case .searching:
            // Words that are on the page, so that something is found.
            let words = app.cells.staticTexts.firstMatch.label.prefix(2)
            let field = app.searchFields.firstMatch
            let button = app.buttons["搜尋"].firstMatch
            guard field.waitForExistence(timeout: 5) || button.exists else { throw Problem(description: "There is no search") }
            (field.exists ? field : button).tap()
            guard app.keyboards.firstMatch.waitForExistence(timeout: 15) else { throw Problem(description: "There is no keyboard") }
            field.typeText(String(words))
            _ = app.activityIndicators.firstMatch.waitForNonExistence(timeout: 12)
        case .landscape: turn(.landscapeLeft)
        case .narrow, .accessibility, .mirrored: break
        }
    }

    func leave(_ state: State) {
        if state == .landscape { turn(.portrait) }
    }

    private func turn(_ orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = orientation
        for _ in 0..<30 {
            if (screen.width > screen.height) == orientation.isLandscape { return }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }
}
