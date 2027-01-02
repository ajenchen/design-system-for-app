@testable import AppDesignSystem
import SwiftUI
import XCTest

/// On a small display the page of something that is gone goes away by itself, and the list keeps what was chosen in it.
@MainActor
final class NoSelectionTests: XCTestCase {
    private enum Way: CaseIterable { case deleted, gone }

    func testRepaired() throws { try walk([10, 10, 10]) }
    func testWithout() throws { try walk([0, 5]) }

    private func walk(_ ways: [Int]) throws {
        continueAfterFailure = true
        for way in ways {
            trialWay = way
            for (name, test) in [
                ("list", testEmptyPageLeavesTheList), ("still to come", testPageThatIsStillToComeStays), ("chosen", testEmptyPageLeavesWhatIsChosen),
            ] as [(String, () throws -> Void)] {
                trialLog = []
                print("\nTRIAL way \(way): \(name)")
                do { try test() } catch { print("\nTRIAL stopped: \(error)") }
                print("\nTRIAL log \(trialLog.joined(separator: " "))")
            }
        }
        print("\nTRIAL end")
    }

    /// Deleted there, or gone because of somebody else. Whoever goes back themselves can open the same one again.
    func testEmptyPageLeavesTheList() throws {
        for columns in Columns.allCases {
            for way in Way.allCases {
                let name = "\(way), \(columns)", loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: columns))
                XCTAssertTrue(hasList(shown), "\(name): people start with the list")
                try tap(2, in: shown, name)
                goBack(shown)
                settle(shown, hasList: true, "\(name): going back leads somewhere else")
                XCTAssertNil(loans.rows.open, name)
                try tap(2, in: shown, name)
                take(2, from: loans, way)
                settle(shown, hasList: true, "\(name): an empty page lies on the list, or the list is gone too")
                XCTAssertNil(loans.rows.open, name)
                try tap(3, in: shown, name)
                shown.close()
            }
        }
    }

    /// A link can open what has not been loaded yet. Its page waits for it.
    func testPageThatIsStillToComeStays() throws {
        for columns in Columns.allCases {
            let loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: columns))
            loans.rows.open = 4
            settle(shown, hasList: false, "\(columns): the page goes before it is there")
            loans.ids.append(4)
            settle(shown, hasList: false, "\(columns): the page goes when it is there")
            XCTAssertEqual(loans.rows.open, 4, "\(columns)")
            shown.close()
        }
    }

    /// The same for somebody who folds the phone while they choose, before or after the page has gone.
    func testEmptyPageLeavesWhatIsChosen() throws {
        for way in Way.allCases {
            for chosen in [Set([1]), []] {
                for isFoldedFirst in [true, false] {
                    let name = "\(way), \(chosen.count) chosen, folded \(isFoldedFirst ? "before" : "after")"
                    let loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: .three))
                    shown.window.traitOverrides.horizontalSizeClass = .regular
                    Shown.wait(0.7)
                    loans.rows.open = 2
                    Shown.wait(0.3)
                    loans.rows.editMode = .active
                    Shown.wait(0.3)
                    loans.rows.chosen = chosen
                    Shown.wait(0.3)
                    XCTAssertEqual(loans.rows.chosen, chosen, "\(name): iOS has emptied it, so this proves nothing")
                    if !isFoldedFirst { take(2, from: loans, way) }
                    shown.window.traitOverrides.horizontalSizeClass = .compact
                    if isFoldedFirst {
                        settle(shown, hasList: false, "\(name): the open page does not stay, so this proves nothing")
                        take(2, from: loans, way)
                    }
                    settle(shown, hasList: true, "\(name): an empty page lies on the list, or the list is gone too")
                    XCTAssertEqual(loans.rows.chosen, chosen, name)
                    XCTAssertTrue(loans.rows.isChoosing, name)
                    if chosen.isEmpty { loans.rows.selected = [1] }
                    loans.rows.selected = []
                    XCTAssertEqual(loans.rows.chosen, [], "\(name): one tap does not take it back")
                    shown.close()
                }
            }
        }
    }

    private func take(_ id: Int, from loans: Loans, _ way: Way) {
        if way == .deleted { loans.rows.open = nil }
        loans.ids.removeAll { $0 == id }
    }

    /// As a finger does it: iOS then first shows the page as it was before.
    private func tap(_ id: Int, in shown: Shown, _ name: String) throws {
        let list = try XCTUnwrap(list(in: shown), name), row = list.numberOfItems(inSection: 0) == 3 ? id - 1 : id - 2
        let path = IndexPath(item: row, section: 0)
        list.selectItem(at: path, animated: false, scrollPosition: [])
        list.delegate?.collectionView?(list, didSelectItemAt: path)
        settle(shown, hasList: false, "\(name): row \(id) opens no page")
    }

    private func goBack(_ shown: Shown) {
        var stacks: [UINavigationController] = []
        func find(_ page: UIViewController?) {
            if let stack = page as? UINavigationController, stack.viewControllers.count > 1 { stacks.append(stack) }
            page?.children.forEach(find)
        }
        find(shown.window.rootViewController)
        XCTAssertFalse(stacks.isEmpty, "There is nothing to go back from")
        stacks.first?.popViewController(animated: true)
    }

    /// It comes to that, and stays so.
    private func settle(_ shown: Shown, hasList: Bool, _ name: String) {
        XCTAssertTrue(Shown.waits { (self.list(in: shown) != nil) == hasList }, name)
        Shown.wait(0.7)
        XCTAssertEqual(list(in: shown) != nil, hasList, "\(name), a moment later")
    }

    /// UIKit takes a page that another one covers off the screen.
    private func list(in shown: Shown) -> UICollectionView? {
        shown.all(UICollectionView.self).first { $0.numberOfSections > 0 && $0.numberOfItems(inSection: 0) > 1 }
    }

    private func hasList(_ shown: Shown) -> Bool { list(in: shown) != nil }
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
