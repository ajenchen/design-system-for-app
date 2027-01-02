import SpecRecorderTesting
import XCTest

// The library has what the tests of every app look for: ForTests.swift.

@MainActor
extension XCUIApplication {
    /// The search of the page or the sheet that was opened last. What a sheet covers cannot be tapped. Beside a list the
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
}
