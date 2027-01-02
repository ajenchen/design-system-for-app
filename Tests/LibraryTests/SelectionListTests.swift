@testable import AppDesignSystem
import XCTest

/// What a list to choose from shows for a text, and what can still be chosen.
@MainActor
final class SelectionListTests: XCTestCase {
    private struct Place: Identifiable {
        let id: String
        var inside: [Place]?
    }

    private func shown(
        _ source: SelectionSource<Place>, _ query: String, _ isEnabled: (Place) -> Bool = { _ in true }
    ) -> [String] {
        switch source.kind.content(for: query, isEnabled: isEnabled) {
        case .sections(let sections): sections.map { "\($0.title ?? "-"): \($0.items.map(\.id).joined(separator: ", "))" }
        case .tree(let items, _): ["tree: \(items.map(\.id).joined(separator: ", "))"]
        case .nothingYet: ["nothing yet"]
        case .noResults: ["no results"]
        case .loading, .failed: ["on its way"]
        }
    }

    /// An item can be in two sections. A search shows it once, and no section without items.
    func testSearchInSections() {
        let source = SelectionSource<Place>.sections(
            [
                SelectionSection("最近用過", [Place(id: "gym")]),
                SelectionSection("其他", [Place(id: "gym"), Place(id: "hall")]),
                SelectionSection("沒有", []),
            ],
            matches: { $0.id.contains($1) }
        )
        XCTAssertEqual(shown(source, ""), ["最近用過: gym", "其他: gym, hall"])
        XCTAssertEqual(shown(source, "gym"), ["最近用過: gym"])
        XCTAssertEqual(shown(source, "hall"), ["其他: hall"])
        XCTAssertEqual(shown(source, "pool"), ["no results"])
        XCTAssertEqual(shown(.sections([]), ""), ["nothing yet"])
    }

    /// A search says where a result is. A level that cannot be chosen leads to what is inside it.
    func testSearchInLevels() {
        let school = Place(id: "school", inside: [
            Place(id: "floor", inside: [Place(id: "room"), Place(id: "lab")]), Place(id: "yard"),
        ])
        let source = SelectionSource<Place>.tree([school, Place(id: "park")], children: \.inside, title: \.id)
        XCTAssertEqual(shown(source, ""), ["tree: school, park"])
        XCTAssertEqual(shown(source, "lab"), ["school › floor: lab"])
        XCTAssertEqual(shown(source, "floor"), ["school: floor"])
        XCTAssertEqual(shown(source, "floor") { $0.inside == nil }, ["school › floor: room, lab"])
        XCTAssertEqual(shown(source, "pool"), ["no results"])
        XCTAssertEqual(shown(.tree([], children: \.inside, title: \.id), ""), ["nothing yet"])
    }

    /// What is chosen can always be taken back, whatever else is not possible.
    func testLimit() {
        func isEnabled(_ place: Place) -> Bool { place.id != "hall" }
        var choices = SelectionChoices<Place>(chosen: ["gym"], limit: 2, isEnabled: isEnabled, choose: { _ in })
        XCTAssertTrue(choices.canChoose(Place(id: "lab")))
        XCTAssertFalse(choices.canChoose(Place(id: "hall")))
        choices.chosen = ["gym", "hall"]
        XCTAssertFalse(choices.canChoose(Place(id: "lab")))
        XCTAssertTrue(choices.canChoose(Place(id: "gym")))
        XCTAssertTrue(choices.canChoose(Place(id: "hall")))
        choices = SelectionChoices<Place>(chosen: ["hall"], takesOne: true, isEnabled: isEnabled, choose: { _ in })
        XCTAssertTrue(choices.canChoose(Place(id: "gym")))
        XCTAssertFalse(choices.canChoose(Place(id: "hall")))
    }
}
