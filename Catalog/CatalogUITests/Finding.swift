import XCTest

@MainActor
extension XCUIApplication {
    /// What opens the search: the field itself, or on a folded iPhone Duo a button in its place.
    var search: XCUIElement {
        let field = searchFields.firstMatch
        return field.waitForExistence(timeout: 5) ? field : buttons["搜尋"].firstMatch
    }

    /// The same on a page that lies on others. Afterwards `searchFields.onTop` is the field in which people write.
    var searchOnTop: XCUIElement {
        let field = searchFields.onTop
        return field.exists && field.isHittable ? field : buttons.matching(identifier: "搜尋").onTop
    }

    /// The way back from the page on top. A folded iPhone Duo has it in the column of buttons at the side.
    var back: XCUIElement { buttons.matching(identifier: "BackButton").onTop }
}

@MainActor
extension XCUIElement {
    /// A tap into a field, until the keyboard is there. It comes late when it is the first time or the machine is slow,
    /// and what is typed before it ends the test.
    func tapToWrite() {
        tap()
        _ = XCUIApplication().keyboards.firstMatch.waitForExistence(timeout: 20)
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
