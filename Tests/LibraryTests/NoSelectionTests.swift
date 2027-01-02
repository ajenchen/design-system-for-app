@testable import AppDesignSystem
import SwiftUI
import XCTest

/// On a small display the page of something that is gone goes away by itself, and the list keeps what was chosen in it.
@MainActor
final class NoSelectionTests: XCTestCase {
    private enum Way: CaseIterable { case deleted, gone }

    /// Deleted there, or gone because of somebody else. Whoever goes back themselves can open the same one again.
    func testEmptyPageLeavesTheList() throws {
        for columns in Columns.allCases {
            for way in Way.allCases {
                let name = "\(way), \(columns)", loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: columns))
                XCTAssertTrue(hasList(shown), "\(name): people start with the list")
                try tap(2, in: loans, shown, name)
                goBack(shown)
                settle(shown, hasList: true, "\(name): going back leads somewhere else")
                XCTAssertNil(loans.rows.open, name)
                try tap(2, in: loans, shown, name)
                take(2, from: loans, way)
                settle(shown, hasList: true, "\(name): an empty page lies on the list, or the list is gone too")
                XCTAssertNil(loans.rows.open, name)
                try tap(3, in: loans, shown, name)
                shown.close()
            }
        }
    }

    /// The empty page behind the list has never heard of them.
    func testRowThatHasJustComeOpens() throws {
        for columns in Columns.allCases {
            let loans = Loans(ids: []), shown = try Shown(LoansPage(loans: loans, columns: columns))
            for ids in [[1, 2, 3], [1, 2, 3, 4]] {
                loans.ids = ids
                Shown.wait(0.3)
                try tap(ids.count, in: loans, shown, "\(columns)")
                goBack(shown)
                settle(shown, hasList: true, "\(columns): going back leads somewhere else")
            }
            shown.close()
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
        for columns in Columns.allCases {
            for way in Way.allCases {
                for chosen in [Set([1]), []] {
                    try leaveWhileChoosing(chosen, columns, way, isFoldedFirst: true)
                    try leaveWhileChoosing(chosen, columns, way, isFoldedFirst: false)
                }
            }
        }
    }

    /// Trial: a finger that is there while the list comes back. Row 1 is chosen, with or without row 3.
    func testTrialFingerWhileTheListComesBack() throws {
        continueAfterFailure = true
        let file = URL(filePath: "/tmp/rows-log.txt")
        var wrong: [String] = []
        for chosen in [Set([1]), [1, 3]] {
            for step in 0..<18 {
                let name = "\(chosen.count) chosen, \(step * 50) ms", loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: .three))
                try choose(chosen, beside: 2, in: loans, shown, name)
                fold(shown)
                settle(shown, hasList: false, "\(name): the open page does not stay, so this proves nothing")
                try? FileManager.default.removeItem(at: file)
                take(2, from: loans, .deleted)
                XCTAssertTrue(Shown.waits { self.list(in: shown) != nil }, name)
                Shown.wait(Double(step) * 0.05)
                let list = try XCTUnwrap(self.list(in: shown), name), path = IndexPath(item: 0, section: 0)
                let cell = list.cellForItem(at: path)
                let middle = cell.map { $0.convert(CGPoint(x: $0.bounds.midX, y: $0.bounds.midY), to: nil) } ?? .zero
                let isReached = shown.window.hitTest(middle, with: nil)?.isDescendant(of: list) == true
                let isMarked = list.indexPathsForSelectedItems?.contains(path) == true, before = loans.rows.chosen
                RowLog.say("the finger")
                if isMarked {
                    list.deselectItem(at: path, animated: false)
                    list.delegate?.collectionView?(list, didDeselectItemAt: path)
                } else {
                    list.selectItem(at: path, animated: false, scrollPosition: [])
                    list.delegate?.collectionView?(list, didSelectItemAt: path)
                }
                Shown.wait(1)
                let isRight = loans.rows.chosen == chosen.subtracting([1])
                print("TURN \(name): at \(middle), a finger reaches it \(isReached), marked \(isMarked), chosen \(before.sorted()) -> \(loans.rows.chosen.sorted()) \(isRight ? "right" : "WRONG")")
                for line in ((try? String(contentsOf: file, encoding: .utf8)) ?? "no log").split(separator: "\n") { print("LOG \(line)") }
                if !isRight { wrong.append("\(name), reached \(isReached)") }
                shown.close()
            }
        }
        XCTAssertEqual(wrong, [])
    }

    private func leaveWhileChoosing(_ chosen: Set<Int>, _ columns: Columns, _ way: Way, isFoldedFirst: Bool) throws {
        let name = "\(way), \(chosen.count) chosen, \(columns), folded \(isFoldedFirst ? "before" : "after")"
        let loans = Loans(), shown = try Shown(LoansPage(loans: loans, columns: columns))
        try choose(chosen, beside: 2, in: loans, shown, name)
        if !isFoldedFirst { take(2, from: loans, way) }
        fold(shown)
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

    /// Only its own page goes, and not the sheet or the whole screen that the list is in.
    func testWhatTheListIsInStays() throws {
        let orders: [(open: Int?, isFoldedFirst: Bool)] = [(nil, true), (2, true), (2, false)]
        for columns in Columns.allCases {
            for (open, isFoldedFirst) in orders {
                let name = "\(columns), \(open == nil ? "nothing" : "one") open, folded \(isFoldedFirst ? "before" : "after")"
                let loans = Loans(), page = UIHostingController(rootView: LoansPage(loans: loans, columns: columns))
                let shown = try Shown(Text("目錄"))
                page.modalPresentationStyle = .fullScreen
                shown.window.rootViewController?.present(page, animated: false)
                Shown.wait(0.5)
                try choose([1], beside: open, in: loans, shown, name)
                if !isFoldedFirst { take(2, from: loans, .deleted) }
                fold(shown)
                Shown.wait(0.7)
                if isFoldedFirst { take(2, from: loans, .deleted) }
                settle(shown, hasList: true, "\(name): the list is not there")
                XCTAssertNotNil(page.presentingViewController, "\(name): all of it has closed")
                shown.close()
            }
        }
    }

    private func choose(_ chosen: Set<Int>, beside open: Int?, in loans: Loans, _ shown: Shown, _ name: String) throws {
        // When somebody has tapped a row, iOS stays on its page.
        if let open { try tap(open, in: loans, shown, name) }
        shown.window.traitOverrides.horizontalSizeClass = .regular
        Shown.wait(0.7)
        XCTAssertEqual(pages(UISplitViewController.self, in: shown).first?.isCollapsed, false, "\(name): the page is not beside the list, so this proves nothing")
        // Beside the list the first row opens by itself.
        if open == nil { loans.rows.open = nil }
        XCTAssertEqual(loans.rows.open, open, name)
        loans.rows.editMode = .active
        Shown.wait(0.3)
        loans.rows.chosen = chosen
        Shown.wait(0.3)
        XCTAssertEqual(loans.rows.chosen, chosen, "\(name): iOS has emptied it, so this proves nothing")
    }

    private func fold(_ shown: Shown) { shown.window.traitOverrides.horizontalSizeClass = .compact }

    private func take(_ id: Int, from loans: Loans, _ way: Way) {
        if way == .deleted { loans.rows.open = nil }
        loans.ids.removeAll { $0 == id }
    }

    /// As a finger does it: iOS then first shows the page as it was before.
    private func tap(_ id: Int, in loans: Loans, _ shown: Shown, _ name: String) throws {
        let list = try XCTUnwrap(self.list(in: shown), name)
        let path = IndexPath(item: try XCTUnwrap(loans.ids.firstIndex(of: id)), section: 0)
        list.selectItem(at: path, animated: false, scrollPosition: [])
        list.delegate?.collectionView?(list, didSelectItemAt: path)
        settle(shown, hasList: false, "\(name): row \(id) opens no page")
    }

    private func goBack(_ shown: Shown) {
        let stack = pages(UINavigationController.self, in: shown).first { $0.viewControllers.count > 1 }
        XCTAssertNotNil(stack, "There is nothing to go back from")
        stack?.popViewController(animated: true)
    }

    /// The outer ones first.
    private func pages<Page: UIViewController>(_: Page.Type, in shown: Shown) -> [Page] {
        guard let root = shown.window.rootViewController else { return [] }
        var found: [Page] = [], left = [root.presentedViewController ?? root]
        while !left.isEmpty {
            let page = left.removeFirst()
            if let page = page as? Page { found.append(page) }
            left = page.children + left
        }
        return found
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
    var ids: [Int]
    var rows = RowSelection<Int>()

    init(ids: [Int] = [1, 2, 3]) { self.ids = ids }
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
