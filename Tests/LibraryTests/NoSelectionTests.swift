@testable import AppDesignSystem
import SwiftUI
import XCTest

/// On a small display the page of something that is gone goes away by itself, and the list keeps what was chosen in it.
@MainActor
final class NoSelectionTests: XCTestCase {
    private enum Way: CaseIterable { case deleted, gone }

    func testWays() throws {
        continueAfterFailure = true
        for way in [0, 10, 10, 10] {
            trialWay = way
            trialLog = []
            print("\nTRIAL way \(way): without choosing")
            try testEmptyPageLeavesTheList()
            print("\nTRIAL log \(trialLog.joined(separator: " "))")
            trialLog = []
            print("\nTRIAL way \(way): while choosing")
            try testEmptyPageLeavesWhatIsChosen()
            print("\nTRIAL log \(trialLog.joined(separator: " "))")
        }
        print("\nTRIAL end")
    }

    /// Deleted there, or gone because of somebody else: in two columns and in three.
    func testEmptyPageLeavesTheList() throws {
        for columns in Columns.allCases {
            for way in Way.allCases {
                let name = "\(way), \(columns)", loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: columns))
                XCTAssertTrue(hasList(shown), "\(name): people start with the list")
                loans.rows.open = 2
                XCTAssertTrue(Shown.waits { !self.hasList(shown) }, "\(name): no page lies on the list")
                Shown.wait(0.7)
                take(2, from: loans, way)
                XCTAssertTrue(Shown.waits { self.hasList(shown) }, "\(name): an empty page lies on the list")
                Shown.wait(0.7)
                XCTAssertTrue(hasList(shown), "\(name): the list goes as well")
                XCTAssertNil(loans.rows.open, name)
                loans.rows.open = 3
                XCTAssertTrue(Shown.waits { !self.hasList(shown) }, "\(name): the next page does not open")
                Shown.wait(0.7)
                XCTAssertFalse(hasList(shown), "\(name): a page with something in it goes too")
                shown.close()
            }
        }
    }

    /// The same for somebody who folds the phone while they choose.
    func testEmptyPageLeavesWhatIsChosen() throws {
        for (way, chosen) in [(Way.deleted, Set([1])), (.gone, [1]), (.deleted, []), (.gone, [])] {
            let name = "\(way), \(chosen.count) chosen", loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: .three))
            shown.window.traitOverrides.horizontalSizeClass = .regular
            Shown.wait(0.7)
            loans.rows.open = 2
            loans.rows.editMode = .active
            loans.rows.chosen = chosen
            Shown.wait(0.7)
            shown.window.traitOverrides.horizontalSizeClass = .compact
            Shown.wait(0.7)
            XCTAssertFalse(hasList(shown), "\(name): the open page does not stay, so this proves nothing")
            take(2, from: loans, way)
            XCTAssertTrue(Shown.waits { self.hasList(shown) }, "\(name): an empty page lies on the list")
            Shown.wait(0.7)
            XCTAssertTrue(hasList(shown), "\(name): the list goes as well")
            XCTAssertEqual(loans.rows.chosen, chosen, name)
            XCTAssertTrue(loans.rows.isChoosing, name)
            shown.close()
        }
    }

    private func take(_ id: Int, from loans: Loans, _ way: Way) {
        if way == .deleted { loans.rows.open = nil }
        loans.ids.removeAll { $0 == id }
    }

    /// UIKit takes a page that another one covers off the screen.
    private func hasList(_ shown: Shown) -> Bool {
        shown.all(UICollectionView.self).contains { $0.numberOfSections > 0 && $0.numberOfItems(inSection: 0) > 1 }
    }
}

@MainActor @Observable
private final class Loans {
    var ids = [1, 2, 3]
    var rows = RowSelection<Int>()
}

/// Also with a stack of its own for the page, as in `EquipmentLoanApp`.
private enum Columns: CaseIterable { case two, twoWithStack, three }

private struct LoansPage: View {
    @Bindable var loans: Loans
    let columns: Columns

    var body: some View {
        split.keepsRows($loans.rows, of: loans.ids)
    }

    @ViewBuilder
    private var split: some View {
        switch columns {
        case .three:
            NavigationSplitView(columnVisibility: $loans.rows.visibility, preferredCompactColumn: $loans.rows.column) {
                List { Text("全部器材") }
            } content: {
                list
            } detail: {
                page
            }
        case .twoWithStack:
            NavigationSplitView { list } detail: { NavigationStack { page } }
        case .two:
            NavigationSplitView { list } detail: { page }
        }
    }

    private var list: some View {
        List(loans.ids, id: \.self, selection: $loans.rows.openOrChosenRows()) { NavigationLink("第\($0)件", value: $0) }
            .environment(\.editMode, $loans.rows.editMode)
    }

    @ViewBuilder
    private var page: some View {
        if let id = loans.ids.first(where: { $0 == loans.rows.open }) {
            Text("第\(id)件的頁面").id(id)
        } else {
            NoSelection("未選取器材")
        }
    }
}
