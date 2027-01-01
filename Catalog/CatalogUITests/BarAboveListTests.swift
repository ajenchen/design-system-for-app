import SpecRecorderTesting
import XCTest

/// From a row of controls of ours below the title it is as far to the first card as from one card to the next: on every
/// device, below both kinds of title, with the usual and the largest text. The title of a group begins where the bar
/// ends, as in iOS. So does a list without cards, the first column of a wide screen.
@MainActor
final class BarAboveListTests: XCTestCase {
    private let toCard: CGFloat = 35
    private let toTitle: CGFloat = 10
    /// Settings has its groups that far apart there.
    private let inSidebar: CGFloat = 10
    private let everywhere = ["ipad", "duo", "duo-folded"]

    override func setUp() async throws {
        continueAfterFailure = true
    }

    func testSegmentsBelowASmallTitle() throws {
        try check("views", of: "SegmentedControl", on: everywhere) { $0.segmentedControls.firstMatch }
    }

    func testSegmentsBelowALargeTitle() throws {
        try check("views-large", of: "SegmentedControl", on: everywhere) { $0.segmentedControls.firstMatch }
    }

    func testFiltersBelowASmallTitle() throws {
        try check("on", of: "FilterBar", on: [], control: firstFilter(in:))
    }

    func testFiltersBelowALargeTitle() throws {
        try check("editor", of: "FilterBar", on: ["ipad", "duo"], control: firstFilter(in:))
    }

    /// The others scroll: with the largest text they reach below the next column, and a card there is not theirs.
    private func firstFilter(in app: XCUIApplication) -> XCUIElement { app.switches["可借用"].firstMatch }

    func testSegmentsAboveATitle() throws {
        try check("columns", of: "Layout", on: ["ipad", "duo"], toTitle) { $0.segmentedControls.firstMatch }
    }

    private func check(
        _ example: String, of component: String, on devices: [String], _ wanted: CGFloat? = nil,
        control: (XCUIApplication) -> XCUIElement
    ) throws {
        let name = "\(component.lowercased())-\(example)"
        let isWanted = try ScreenRecorder.isWanted(name, in: component, devices: devices)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("\(name)-distance", scene: "\(component)/\(example)")
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look == .largest { try recorder.restart(.largest) }
            let control = control(recorder.app)
            XCTAssertTrue(control.waitForExistence(timeout: 10), "\(name), \(look)")
            let bar = control.frame
            let first = try firstCell(below: bar, in: recorder.app)
            let distance = first.frame.minY - bar.maxY
            print("BAR \(name) \(look): \(distance)")
            let expected = wanted ?? (first.isInSidebar ? inSidebar : toCard)
            XCTAssertEqual(distance, expected, accuracy: 1, "\(name), \(look): \(bar) and \(first)")
        }
    }

    private struct Cell {
        let frame: CGRect
        /// iOS gives a list this name where it draws it without cards.
        let isInSidebar: Bool
    }

    /// In the same column. A row that has scrolled behind the control does not count.
    private func firstCell(below bar: CGRect, in app: XCUIApplication) throws -> Cell {
        var cells: [Cell] = []
        func look(at element: any XCUIElementSnapshot, isInSidebar: Bool) {
            if element.elementType == .cell { cells.append(Cell(frame: element.frame, isInSidebar: isInSidebar)) }
            let isSidebar = element.elementType == .collectionView && element.label == "側邊欄"
            element.children.forEach { look(at: $0, isInSidebar: isInSidebar || isSidebar) }
        }
        look(at: try app.snapshot(), isInSidebar: false)
        let below = cells.filter { cell in
            cell.frame.maxY > bar.maxY && cell.frame.minX < bar.maxX && cell.frame.maxX > bar.minX
        }
        return try XCTUnwrap(below.min { $0.frame.minY < $1.frame.minY }, "A list below \(bar)")
    }
}
