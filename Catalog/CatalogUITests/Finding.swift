import SpecRecorderTesting
import XCTest

@MainActor
extension XCUIApplication {
    /// Where the keyboard begins. The element that is called a keyboard has only the keys, without the row of suggestions
    /// above them, which covers what is behind it as well.
    var keyboardTop: CGFloat {
        let suggestions = descendants(matching: .any)["SystemInputAssistantView"].firstMatch
        let keys = keyboards.firstMatch.frame.minY
        return suggestions.exists ? min(suggestions.frame.minY, keys) : keys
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

    /// Pulls a sheet down where its title stands, when it has none or nobody knows its name.
    func pullDownSheet() {
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
        start.press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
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
        allowSlowEnd()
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
}

extension XCTestCase {
    /// Now and then XCTest waits a minute for an app that does not end, and calls that a failure. `ScreenRecorder` then
    /// asks the app for its page, ends it once more when it does not answer, and fails when the page does not come. So the
    /// first one is no failure yet. Everything else still is: `ExpectedFailureTests` is about what such a test does next.
    func allowSlowEnd() {
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        options.issueMatcher = { $0.compactDescription.contains("Failed to terminate") }
        XCTExpectFailure("The app may take long to end", options: options)
    }
}

/// Here and not in its file, because that one counts for every recording.
extension ExampleTests {
    override func setUp() {
        super.setUp()
        allowSlowEnd()
    }
}

@MainActor
extension XCUIElement {
    /// Pulls a row aside until what is behind it is there. Not `swipeLeft()`: a swipe across the whole row already does the
    /// first action. A simulator that is still busy does not notice the finger every time, so it pulls again.
    func pullAside(by way: CGFloat, until action: XCUIElement) -> Bool {
        for go in 1...3 {
            let start = coordinate(withNormalizedOffset: CGVector(dx: way < 0 ? 0.8 : 0.3, dy: 0.5))
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: way, dy: 0)), withVelocity: .slow,
                thenHoldForDuration: 0.1
            )
            if action.waitForExistence(timeout: 5) { return true }
            print("PULLED ASIDE \(go) times, and nothing is there")
        }
        return false
    }
}

@MainActor
extension XCUIApplication {
    /// All that the page shows, once it stands still: two looks in a row are the same. One look tells everything and
    /// takes as long as a question about one thing.
    func standing() throws -> any XCUIElementSnapshot {
        var page = try snapshot()
        for _ in 0..<20 {
            RunLoop.current.run(until: .now + 0.3)
            let before = page
            page = try snapshot()
            let (then, now) = (before.dictionaryRepresentation, page.dictionaryRepresentation)
            if NSDictionary(dictionary: then).isEqual(to: now) { break }
        }
        return page
    }
}

@MainActor
extension XCUIElementSnapshot {
    /// The first one, here or further in.
    func first(where isIt: (any XCUIElementSnapshot) -> Bool) -> (any XCUIElementSnapshot)? {
        if isIt(self) { return self }
        for child in children {
            if let found = child.first(where: isIt) { return found }
        }
        return nil
    }
}
