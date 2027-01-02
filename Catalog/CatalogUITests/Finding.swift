import SpecRecorderTesting
import XCTest

@MainActor
extension XCUIApplication {
    /// Where a finger goes and how wide the screen is. Never from the app itself: its frame stays upright on an open iPhone
    /// Duo, so a finger that counts from it goes elsewhere, and a test passes that has touched nothing.
    var window: XCUIElement { windows.firstMatch }

    /// Where the keyboard begins. The element that is called a keyboard has only the keys, without the row of suggestions
    /// above them, which covers what is behind it as well.
    var keyboardTop: CGFloat {
        let suggestions = descendants(matching: .any)["SystemInputAssistantView"].firstMatch
        let keys = keyboards.firstMatch.frame.minY
        return suggestions.exists ? min(suggestions.frame.minY, keys) : keys
    }

    /// What opens the search: the field itself, or on a folded iPhone Duo a button in its place.
    var search: XCUIElement {
        let field = searchFields.firstMatch
        return field.waitForExistence(timeout: 5) ? field : buttons["搜尋"].firstMatch
    }

    /// The same on the page or the sheet that was opened last. What a sheet covers cannot be tapped. Beside a list the
    /// page stands on its right, and there an iPhone Duo can have a button for the page and a field for the list.
    /// Afterwards `typeText` of the app writes into it.
    var searchOnTop: XCUIElement {
        let ways = descendants(matching: .any).matching(NSPredicate(
            format: "elementType == %d OR (elementType == %d AND label == %@)",
            XCUIElement.ElementType.searchField.rawValue, XCUIElement.ElementType.button.rawValue, "搜尋"
        ))
        _ = ways.firstMatch.waitForExistence(timeout: 10)
        let all = ways.allElementsBoundByIndex
        guard let top = all.filter({ $0.isHittable }).max(by: { $0.frame.midX < $1.frame.midX }) ?? all.last
        else { return ways.firstMatch }
        // The field that somebody writes in comes first on iPad, so a number would mean the other one from then on.
        let named = ways.matching(NSPredicate(format: "elementType == %d AND label == %@", top.elementType.rawValue, top.label))
        return named.count == 1 ? named.firstMatch : top
    }

    /// The way back from the page on top. A folded iPhone Duo has it in the column of buttons at the side.
    var back: XCUIElement { buttons.matching(identifier: "BackButton").onTop }

    /// The window in which iOS asks for a rating belongs to no app. It stays over every page that comes after it, in
    /// every test until the app starts again, and takes each touch: six tests of rows once failed after `RatingTests`.
    func answerRatingWindow() {
        for _ in 0..<ScreenRecorder.Look.allCases.count {
            let later = buttons["Not Now"].firstMatch
            // The next one comes a moment after the one before it is gone.
            guard later.waitForExistence(timeout: 1) else { return }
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

    /// By itself a quick finger, after which a list goes on to its end.
    func flickUp(_ velocity: XCUIGestureVelocity = .fast) {
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.75))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: 0)
    }

    /// Waits for the keyboard and scrolls up to three times: a finger that comes while the keyboard still moves is lost
    /// sometimes. The finger stays above it.
    func closesKeyboardByScrolling() -> Bool {
        let keyboard = keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 20), debugDescription)
        let finger = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        for _ in 0..<3 where keyboard.exists {
            finger.press(forDuration: 0.1, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -150)))
            _ = keyboard.waitForNonExistence(timeout: 3)
        }
        return !keyboard.exists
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

    /// The question before something is gone for good. By tapping next to it, as people do. Where it stands depends on
    /// the device.
    func closeQuestion(about answer: String = "捨棄所作更動") {
        let question = buttons[answer].firstMatch
        for place in [CGVector(dx: 0.75, dy: 0.1), CGVector(dx: 0.2, dy: 0.1), CGVector(dx: 0.5, dy: 0.6)]
        where question.exists {
            window.coordinate(withNormalizedOffset: place).tap()
            _ = question.waitForNonExistence(timeout: 2)
        }
    }
}

private let device = ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone"

/// The test whose first page this run records.
@MainActor private var testOfThisRun: String?

/// What a complete recording has on this device: `layout-rows-edit`, `equipment-loan-borrow`.
@MainActor private let pagesOfThisDevice = Result {
    struct Page: Decodable {
        let id: String?, devices: [String]?, iphone: Bool?
        var isRecorded: Bool { device == "iphone" ? iphone ?? true : devices?.contains(device) == true }
    }
    struct Component: Decodable {
        let component: String, examples: [Page]
    }
    let definitions = try ScreenRecorder.definitions
    return try FileManager.default.subpathsOfDirectory(atPath: definitions.path).reduce(into: Set<String>()) { pages, path in
        let file = definitions.appending(path: path), name = file.lastPathComponent
        if name.hasSuffix(".examples.json") {
            let set = try JSONDecoder().decode(Component.self, from: Data(contentsOf: file))
            pages.formUnion(set.examples.filter(\.isRecorded).map { "\(set.component.lowercased())-\($0.id ?? "")" })
        } else if name.hasSuffix(".flow.json"), try JSONDecoder().decode(Page.self, from: Data(contentsOf: file)).isRecorded {
            pages.insert(String(name.dropLast(".flow.json".count)))
        }
    }
}

@MainActor
extension XCTestCase {
    /// Skips a test in a run that does not record the first page it opens, with what `ScreenRecorder.isWanted` takes. The
    /// pages it opens after that one may be recorded by another Mac. So each test runs once in a complete recording.
    func skipUnlessWanted(_ name: String, in group: String, devices: [String]? = nil, iphone: Bool = true) throws {
        guard testOfThisRun != self.name else { return }
        let isWanted = try ScreenRecorder.isWanted(name, in: group, devices: devices, iphone: iphone)
        let isForIt = device == "iphone" ? iphone : devices?.contains(device) == true
        XCTAssertTrue(
            try isWanted || !isForIt || pagesOfThisDevice.get().contains(name),
            "Nobody records \(name) on \(device), so this test would never run"
        )
        try XCTSkipUnless(isWanted, "This run does not record it")
        testOfThisRun = self.name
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
        // What lies behind a sheet is there before the sheet is.
        for _ in 0..<8 {
            if let top = allElementsBoundByIndex.last(where: { $0.isHittable }) { return top }
            RunLoop.current.run(until: .now + 0.25)
        }
        return allElementsBoundByIndex.last ?? firstMatch
    }
}
