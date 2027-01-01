import SpecRecorderTesting
import XCTest

@MainActor
extension XCUIApplication {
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

    /// Pulls a sheet down by its title bar, and waits until it is gone or back in its place.
    func pullDown(_ bar: XCUIElement) {
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        _ = bar.waitForNonExistence(timeout: 3)
    }

    /// The question before changes are thrown away. By tapping next to it, as people do. Where it stands depends on the
    /// device.
    func closeQuestion() {
        let discard = buttons["捨棄所作更動"].firstMatch
        for place in [CGVector(dx: 0.75, dy: 0.1), CGVector(dx: 0.2, dy: 0.1), CGVector(dx: 0.5, dy: 0.6)]
        where discard.exists {
            coordinate(withNormalizedOffset: place).tap()
            _ = discard.waitForNonExistence(timeout: 2)
        }
    }
}

@MainActor
extension XCTestCase {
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
            let screen = windows.firstMatch.frame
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
