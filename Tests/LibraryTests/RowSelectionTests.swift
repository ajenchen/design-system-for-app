@testable import AppDesignSystem
import SwiftUI
import XCTest

/// What is open and what is chosen in a list beside a page: List.spec.md, and NavigationBar.spec.md 「寬螢幕」.
final class RowSelectionTests: XCTestCase {
    private typealias Rows = RowSelection<Int>

    /// The list 1, 2, 3, and the row that somebody has tapped.
    private func list(beside: Bool, tapped: Int? = nil) -> Rows {
        var rows = Rows()
        turn(&rows, beside: beside)
        if let tapped { tap(tapped, in: &rows) }
        return rows
    }

    /// The phone is folded or opened, and `.keepsRows` does this.
    private func turn(_ rows: inout Rows, beside: Bool, _ ids: [Int] = [1, 2, 3]) {
        let before = rows.open
        rows.has(room: beside, for: ids)
        if rows.open != before { rows.follow() }
    }

    private func tap(_ id: Int, in rows: inout Rows) {
        rows.selected = [id]
        rows.follow()
    }

    /// People see the first row open beside the list, and only the list where it is alone.
    func testFirstRowIsOpenOnlyBesideTheList() {
        XCTAssertEqual(list(beside: true).open, 1)
        XCTAssertEqual(list(beside: true).column, .detail, "Folded, the page that opened by itself goes")
        XCTAssertEqual(Rows().column, .content, "People start with the groups")
        var rows = list(beside: false)
        XCTAssertNil(rows.open, "A page lies on the list")
        turn(&rows, beside: true)
        XCTAssertEqual(rows.open, 1, "Nothing is open after the phone was opened")
    }

    /// An app that starts with one page shows that one, on both displays.
    func testAppCanStartWithAPage() {
        for beside in [true, false] {
            var rows = Rows(open: 3)
            XCTAssertEqual(rows.column, .detail, "Beside: \(beside)")
            turn(&rows, beside: beside)
            XCTAssertEqual(rows.open, 3, "Beside: \(beside)")
        }
    }

    /// The page that somebody has opened is still there when they fold the phone and open it again.
    func testOpenPageStaysWhenThePhoneIsFolded() {
        var rows = list(beside: true, tapped: 2)
        for beside in [false, true, false] {
            turn(&rows, beside: beside)
            XCTAssertEqual(rows.open, 2, "Beside: \(beside)")
            XCTAssertEqual(rows.column, .detail, "Beside: \(beside), the list lies on the page")
        }
    }

    /// Whoever goes back on a small display sees the list, and the row that they left is no longer marked.
    func testGoingBackClosesThePage() {
        var rows = list(beside: false, tapped: 2)
        XCTAssertEqual(rows.column, .detail, "The tap opens nothing")
        rows.selected = []
        rows.follow()
        XCTAssertNil(rows.open)
        XCTAssertEqual(rows.column, .content)
    }

    /// When the rows come late, the first one opens beside the list, and on a small display none.
    func testFirstRowOpensWhenTheListFills() {
        for (beside, open) in [(true, 1), (false, nil)] as [(Bool, Int?)] {
            var rows = Rows()
            turn(&rows, beside: true, [])
            XCTAssertNil(rows.open)
            turn(&rows, beside: beside, [])
            rows.show([1, 2, 3])
            XCTAssertEqual(rows.open, open, "Beside: \(beside)")
        }
    }

    /// Whoever deletes the open page has no page beside the list, and no empty page on a small display.
    func testNothingOpensAfterTheOpenPageIsDeleted() {
        var rows = list(beside: true, tapped: 2)
        rows.open = nil
        rows.follow()
        rows.show([1, 3])
        XCTAssertNil(rows.open, "Another page opens by itself")
        turn(&rows, beside: false, [1, 3])
        XCTAssertEqual(rows.column, .content, "Nobody asks iOS for the list")
    }

    /// A page that somebody opened while the list had nothing in it stays when the list fills.
    func testWhatSomebodyOpensIsNotReplaced() {
        var rows = Rows()
        turn(&rows, beside: true, [])
        rows.open = 2
        rows.follow()
        rows.show([1, 2, 3])
        XCTAssertEqual(rows.open, 2, "The first row takes the place of the page that somebody opened")
    }

    /// In another group only what is in that one too is still open, and nothing opens by itself, also when the list was empty.
    func testAnotherGroupOpensNothing() {
        for (ids, open) in [([1, 3], nil), ([2, 3], 2)] as [([Int], Int?)] {
            var rows = list(beside: true, tapped: 2)
            rows.editMode = .active
            rows.visibility = .all
            rows.show(ids, ofAnotherGroup: true)
            XCTAssertEqual(rows.open, open, "\(ids)")
            XCTAssertFalse(rows.isChoosing, "\(ids): somebody goes on choosing what they no longer see")
            XCTAssertEqual(rows.visibility, .doubleColumn, "\(ids): the groups lie on the list")
        }
        var rows = Rows()
        turn(&rows, beside: true, [])
        rows.show([1, 2], ofAnotherGroup: true)
        XCTAssertNil(rows.open, "The first row of another group opens by itself")
    }

    /// The page beside the list stays, and its row is marked again, when choosing is over. On a small display no row stays
    /// marked, because a tap on it would open nothing.
    func testChoosingLeavesThePageBesideTheList() {
        for (beside, open) in [(true, 2), (false, nil)] as [(Bool, Int?)] {
            var rows = list(beside: true, tapped: 2)
            rows.editMode = .active
            XCTAssertEqual(rows.selected, [], "The open row is chosen before anybody has chosen it")
            rows.selected = [1, 3]
            XCTAssertEqual(rows.open, 2, "Choosing opens a page")
            turn(&rows, beside: beside)
            rows.editMode = .inactive
            rows.stopChoosing()
            XCTAssertEqual(rows.open, open, "Beside: \(beside)")
            // iOS does that after choosing.
            rows.selected = []
            XCTAssertEqual(rows.selected, Set([open].compactMap(\.self)), "Beside: \(beside), another row is marked")
            XCTAssertEqual(rows.chosen, [], "Beside: \(beside), what was chosen is chosen again the next time")
        }
    }

    /// Whoever folds the phone while they choose stays on the open page, and finds what they chose when they go back to the list.
    /// There they can still take it back.
    func testChoosingGoesOnWhenThePhoneIsFolded() {
        var rows = list(beside: true, tapped: 2)
        rows.editMode = .active
        rows.selected = [3]
        for beside in [false, true, false] {
            turn(&rows, beside: beside)
            XCTAssertEqual(rows.chosen, [3], "Beside: \(beside)")
            XCTAssertEqual(rows.open, 2, "Beside: \(beside)")
            XCTAssertEqual(rows.column, .detail, "Beside: \(beside)")
        }
        // iOS does that when somebody goes back.
        rows.selected = []
        XCTAssertEqual(rows.chosen, [3], "Going back takes away what was chosen")
        rows.selected = []
        XCTAssertEqual(rows.chosen, [], "The last chosen row stays chosen")
    }

    /// Whoever begins to choose on a small display, opens the phone, finishes and folds it again sees the page that was
    /// beside the list.
    func testPageThatOpenedWhileChoosingStays() {
        var rows = list(beside: false)
        rows.editMode = .active
        rows.selected = [3]
        turn(&rows, beside: true)
        XCTAssertEqual(rows.open, 1)
        rows.editMode = .inactive
        rows.stopChoosing()
        turn(&rows, beside: false)
        XCTAssertEqual(rows.column, .detail, "The list lies on the page")
    }

    /// With a keyboard or a trackpad people choose several rows at once: the list begins to choose, and the page stays.
    func testSeveralRowsBeginChoosing() {
        var rows = list(beside: true, tapped: 2)
        rows.selected = [2, 3]
        XCTAssertTrue(rows.isChoosing)
        // iOS can do that when edit mode begins.
        rows.selected = []
        XCTAssertEqual(rows.chosen, [2, 3])
        XCTAssertEqual(rows.open, 2, "Another page is open")
        rows.show([1, 3])
        rows.selected = []
        XCTAssertEqual(rows.chosen, [], "The last chosen row stays chosen")
    }

    /// Whoever takes back all chosen rows in one movement, with a trackpad or a keyboard, is not iOS.
    func testAllRowsAreTakenBackAtOnce() {
        var rows = list(beside: true, tapped: 1)
        rows.editMode = .active
        rows.selected = [1, 2]
        rows.selected = []
        XCTAssertEqual(rows.chosen, [], "The rows are chosen again")
        XCTAssertEqual(rows.open, 1, "The page closes")
        rows.editMode = .inactive
        // The first time it is iOS, and the second time it is not.
        rows.selected = [2, 3]
        rows.selected = []
        rows.selected = []
        XCTAssertEqual(rows.chosen, [], "The rows are chosen again")
    }

    /// A chosen row that a search hides is no longer chosen, and the page that it hides stays.
    func testRowsThatGoAreNotChosen() {
        var rows = list(beside: true, tapped: 1)
        rows.editMode = .active
        rows.selected = [1, 2]
        rows.show([2, 3])
        XCTAssertEqual(rows.chosen, [2], "Somebody can change what they no longer see")
        XCTAssertEqual(rows.open, 1, "A search closes the page")
    }

    /// An open iPhone Duo that is held upright hides the list. It is there again after the phone was folded.
    func testListComesBackWhenThePhoneIsFolded() {
        var rows = list(beside: true)
        rows.visibility = .detailOnly
        turn(&rows, beside: false)
        XCTAssertEqual(rows.visibility, .doubleColumn)
    }
}
