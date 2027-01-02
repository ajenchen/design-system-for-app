import XCTest

// What the tests of every app need, and nothing that records: a change here makes no recording out of date
// (plan-recordings.mjs).

@MainActor
public extension XCUIApplication {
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

    /// Pulls a sheet down by its title bar, and waits until it is gone or back in its place.
    func pullDown(_ bar: XCUIElement) {
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        _ = bar.waitForNonExistence(timeout: 3)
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
public extension XCUIElementQuery {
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

@MainActor
public extension XCTestCase {
    /// Turns the phone on its side until the test ends. It does not lie there for the recordings after it, even when the
    /// test stops at a failure: that one skips every `defer`.
    func layOnItsSide(_ app: XCUIApplication) {
        addTeardownBlock { @MainActor in app.putUpright() }
        XCUIDevice.shared.orientation = .landscapeLeft
    }
}

/// The apps of iOS in a simulator.
@MainActor
public enum SystemApps {
    /// The apps that this simulator turned out not to have.
    public private(set) static var missing: Set<String> = []
    private static var hasWaitedForApps = false

    /// Launches an app of iOS and says whether it is there, because not every simulator has every one. Only this tells:
    /// the files of a missing one are there all the same.
    public static func launch(_ app: XCUIApplication, _ bundle: String) -> Bool {
        guard !missing.contains(bundle) else { return false }
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        return XCTExpectFailure("\(bundle) may be missing", options: options) {
            app.launch()
            if !isRunning(app), !hasWaitedForApps {
                // Just after its first start a simulator does not know its own apps yet.
                hasWaitedForApps = true
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 20))
                app.launch()
            }
            guard !isRunning(app) else { return true }
            missing.insert(bundle)
            print("NOT HERE \(bundle), on \(ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone")")
            return false
        }
    }

    private static func isRunning(_ app: XCUIApplication) -> Bool {
        app.state != .notRunning && app.state != .unknown
    }

    /// An app that opens while another one is in front gets a link back to it below the clock.
    public static func goHome() {
        if XCUIDevice.shared.orientation == .landscapeLeft { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.press(.home)
        _ = XCUIApplication(bundleIdentifier: "com.apple.springboard").wait(for: .runningForeground, timeout: 10)
    }
}

/// The photos of a simulator, and the page of iOS on which people choose them.
@MainActor
public enum PhotoLibrary {
    /// Its library is empty until Photos has run once. The iPhone Duo of Xcode 27.1 has no Photos: it gets its photos from
    /// scripts/ios/add-photos.sh.
    public static func fill() {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        // Just after its first start a simulator does not know its own apps yet, and then opening one fails the test.
        _ = home.icons.matching(NSPredicate(format: "label IN {'照片', 'Photos'}")).firstMatch
            .waitForExistence(timeout: 60)

        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        guard SystemApps.launch(photos, "com.apple.mobileslideshow") else { return }
        let welcome = photos.buttons.matching(NSPredicate(format: "label IN {'繼續', 'Continue'}")).firstMatch
        if welcome.waitForExistence(timeout: 20) { welcome.tap() }
        _ = photos.images["PXGGridLayout-Info"].firstMatch.waitForExistence(timeout: 60)

        photos.terminate()
        SystemApps.goHome()
    }

    /// The photos to choose from, once they are there. iOS shows them in a process of its own, and they have a name for
    /// machines or one for people.
    public static func choices(in app: XCUIApplication) -> XCUIElementQuery {
        let photos = app.images.matching(
            NSPredicate(format: "identifier == %@ OR label BEGINSWITH %@", "PXGGridLayout-Info", "照片")
        )
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 60), "The library of iOS shows no photo")
        // That process starts for the first time on this machine. It has photos early, but no answers for them.
        RunLoop.current.run(until: .now + 45)
        return photos
    }
}
