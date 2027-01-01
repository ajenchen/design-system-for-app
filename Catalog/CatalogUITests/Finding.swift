import SpecRecorderTesting
import XCTest

@MainActor
extension XCUIApplication {
    /// Where a finger goes and how wide the screen is. Never from the app itself: its frame stays upright on an open iPhone
    /// Duo, so a finger that counts from it goes elsewhere, and a test passes that has touched nothing.
    var window: XCUIElement { windows.firstMatch }

    /// What opens the search: the field itself, or on a folded iPhone Duo a button in its place.
    var search: XCUIElement {
        let field = searchFields.firstMatch
        return field.waitForExistence(timeout: 5) ? field : buttons["搜尋"].firstMatch
    }

    /// The way back from the page on top. A folded iPhone Duo has it in the column of buttons at the side.
    var back: XCUIElement { buttons.matching(identifier: "BackButton").onTop }

    /// The window in which iOS asks for a rating belongs to no app. It stays over every page that comes after it, in
    /// every test until the app starts again, and takes each touch: six tests of rows once failed after `RatingTests`.
    func answerRatingWindow() {
        for _ in 0..<ScreenRecorder.Look.allCases.count {
            let later = buttons["Not Now"].firstMatch
            guard later.exists else { return }
            later.tap()
            _ = later.waitForNonExistence(timeout: 5)
        }
    }

    /// One of the segments below a title. It is a tab since iOS 27, and a button before.
    func segment(_ label: String) -> XCUIElement {
        let types = [XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.tab.rawValue]
        return descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND elementType IN %@", label, types)).firstMatch
    }

<<<<<<< HEAD
    /// The row of somebody or something, when other rows have the same words further on. Where several can be chosen, iOS
    /// marks the row itself.
    func row(beginningWith words: String) -> XCUIElement {
        cells.containing(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
    }

    /// A button that says more after its name, such as what was chosen.
    func button(beginningWith words: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
    }

    /// Leaves a search or a sheet. A folded iPhone Duo has the button in the column at the side.
    func cancel() {
        buttons.matching(NSPredicate(format: "label IN %@", ["取消", "關閉"])).onTop.tap()
    }

    /// Opens the calendar of a date, counted from the top of the page, and finds a day in it.
    func openCalendar(of date: Int, at day: String) -> XCUIElement {
        datePickers.element(boundBy: date).buttons.firstMatch.tap()
        let button = button(beginningWith: day)
        XCTAssertTrue(button.waitForExistence(timeout: 5), "The calendar has \(day)")
        return button
    }

    /// The calendar stays open after a choice. A tap beside it closes it.
    func choose(day: String, of date: Int) {
        openCalendar(of: date, at: day).tap()
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        XCTAssertTrue(buttons["DatePicker.NextMonth"].firstMatch.waitForNonExistence(timeout: 5))
    }

    /// A quick finger, after which a list goes on to its end.
    func flickUp() {
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.75))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
=======
    /// A form closes the keyboard when somebody scrolls. The finger starts on something that stands in the form:
    /// `swipeUp` of the whole form would start on the keyboard.
    func scrollUntilKeyboardCloses(from place: XCUIElement) {
        let keyboard = keyboards.firstMatch
        let finger = place.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // A finger that comes while the keyboard still moves is lost sometimes.
        for _ in 0..<3 where keyboard.exists {
            finger.press(forDuration: 0.1, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -150)))
            _ = keyboard.waitForNonExistence(timeout: 3)
        }
        XCTAssertFalse(keyboard.exists, debugDescription)
>>>>>>> b5f25931 (Pages that open to write one field have the cursor there: signing in by email, its code, and why something is borrowed.)
    }

    /// Pulls a sheet down by its title bar, and waits until it is gone or back in its place.
    func pullDown(_ bar: XCUIElement) {
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        _ = bar.waitForNonExistence(timeout: 3)
    }

    /// Pulls a sheet down where its title stands, when it has none or nobody knows its name.
    func pullDownSheet() {
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
        start.press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
    }

    /// The question before changes are thrown away. By tapping next to it, as people do. Where it stands depends on the
    /// device.
    func closeQuestion() {
        let discard = buttons["捨棄所作更動"].firstMatch
        for place in [CGVector(dx: 0.75, dy: 0.1), CGVector(dx: 0.2, dy: 0.1), CGVector(dx: 0.5, dy: 0.6)]
        where discard.exists {
            window.coordinate(withNormalizedOffset: place).tap()
            _ = discard.waitForNonExistence(timeout: 2)
        }
    }
}

@MainActor
extension XCTestCase {
    /// Skips a test in a run that did not ask for its recording, with what `ScreenRecorder.isWanted` takes.
    func skipUnlessWanted(_ name: String, in group: String, devices: [String]? = nil, iphone: Bool = true) throws {
        let isWanted = try ScreenRecorder.isWanted(name, in: group, devices: devices, iphone: iphone)
        try XCTSkipUnless(isWanted, "This run does not record it")
    }

    /// For when nothing on the page tells that iOS is done.
    func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: .now + seconds)
    }

    /// Looks up to 20 times whether something has become true.
    func becomesTrue(every seconds: TimeInterval = 0.1, _ condition: () -> Bool) -> Bool {
        for _ in 0..<20 {
            if condition() { return true }
            pause(seconds)
        }
        return condition()
    }

    /// Turns the phone on its side until the test ends. It does not lie there for the recordings after it, even when the
    /// test stops at a failure: that one skips every `defer`.
    func layOnItsSide(_ app: XCUIApplication) {
        addTeardownBlock { @MainActor in app.putUpright() }
        XCUIDevice.shared.orientation = .landscapeLeft
    }
}

@MainActor
extension XCUIApplication {
    /// Waits until the phone stands. An app that is closed too early leaves it on its side.
    func putUpright() {
        XCUIDevice.shared.orientation = .portrait
        func isLying() -> Bool {
            let screen = window.frame
            return screen.width > screen.height
        }
        for _ in 0..<50 where isLying() {
            RunLoop.current.run(until: .now + 0.1)
        }
        XCTAssertFalse(isLying(), "The phone lies on its side, and so will every recording after this one")
    }
}

@MainActor
extension XCUIElementQuery {
    /// A sheet and what lies behind it can hold the same words. Only what is in the sheet can be tapped.
    var onTop: XCUIElement {
        _ = firstMatch.waitForExistence(timeout: 10)
        let all = allElementsBoundByIndex
        return all.last { $0.isHittable } ?? all.last ?? firstMatch
    }
}
