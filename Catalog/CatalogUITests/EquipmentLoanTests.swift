import SpecRecorderTesting
import XCTest

/// Walks through the flows in Products/EquipmentLoan/*.flow.json. The names of the screens are the names of the nodes
/// there.
@MainActor
final class EquipmentLoanTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testBorrow() throws {
        let recorder = try ScreenRecorder.flow("equipment-loan-borrow", product: "equipment-loan")
        let app = recorder.app
        try recorder.shoot("list")
        let isBesideItem = app.collectionViews.firstMatch.frame.width < app.windows.firstMatch.frame.width * 0.8
        XCTAssertEqual(app.navigationBars["三腳架"].exists, isBesideItem, "Only beside the list the first one is open")
        try recorder.step(from: "list", to: "sort", on: app.buttons["更多"].firstMatch)

        try recorder.restart()
        // A filter that is on or off is a switch for some versions of iOS and a button for others.
        let available = [app.switches["可借用"].firstMatch, app.buttons["可借用"].firstMatch]
        try recorder.step(from: "list", to: "available", on: available.first(where: \.exists) ?? available[0])
        try recorder.step(from: "available", to: "places", on: app.buttons["取件地點"].firstMatch)
        try recorder.step(from: "places", to: "filtered", on: app.buttons["圖書室"].firstMatch)

        try recorder.restart()
        let telescope = app.cells.containing(NSPredicate(format: "label CONTAINS %@", "天文望遠鏡")).firstMatch
        try recorder.step(from: "list", to: "detail", on: telescope)
        try recorder.step(from: "detail", to: "form", on: app.buttons["借用"].firstMatch)
        let purpose = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "選填")).firstMatch
        try recorder.step(from: "form", to: "purpose", on: purpose) {
            $0.write("看月全食")
        }
        let bar = app.navigationBars["借用天文望遠鏡"].firstMatch
        let discard = app.buttons["捨棄所作更動"].firstMatch
        try recorder.step(from: "purpose", to: "leaving", on: bar) { pullDown($0, in: app) }
        XCTAssertTrue(discard.exists, "Nothing asks when the sheet is pulled down")
        closeQuestion(in: app)
        XCTAssertTrue(bar.isHittable, "What was filled in is gone after the sheet was pulled down")
        // A folded iPhone Duo has it in the column of buttons at the side.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["取消", "關閉"])).onTop.tap()
        XCTAssertTrue(discard.waitForExistence(timeout: 5), "The cancel button does not ask")
        closeQuestion(in: app)
        try recorder.step(from: "purpose", to: "borrowed", on: app.buttons["確認借用"].firstMatch)

        try recorder.restart()
        let field = app.searchFields.firstMatch
        try recorder.step(from: "list", to: "search", on: app.search) {
            $0.startWriting()
            field.typeText("燈")
        }
        try recorder.step(from: "search", to: "no-results", on: field) {
            $0.write(XCUIKeyboardKey.delete.rawValue + "帳篷")
        }

        try recorder.change(from: "detail", to: "dark") {
            try recorder.restart(.dark)
            telescope.tap()
        }
        try recorder.change(from: "dark", to: "largest") {
            try recorder.restart(.largest)
            telescope.tap()
        }
        try recorder.finish()
    }

    private func pullDown(_ bar: XCUIElement, in app: XCUIApplication) {
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        _ = bar.waitForNonExistence(timeout: 3)
    }

    /// By tapping next to it, as people do. Where it stands depends on the device.
    private func closeQuestion(in app: XCUIApplication) {
        let discard = app.buttons["捨棄所作更動"].firstMatch
        for place in [CGVector(dx: 0.75, dy: 0.1), CGVector(dx: 0.2, dy: 0.1), CGVector(dx: 0.5, dy: 0.6)]
        where discard.exists {
            app.coordinate(withNormalizedOffset: place).tap()
            _ = discard.waitForNonExistence(timeout: 2)
        }
    }
}
