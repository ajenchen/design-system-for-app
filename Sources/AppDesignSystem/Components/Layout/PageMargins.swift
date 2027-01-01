import SwiftUI
import UIKit

extension View {
    /// Gives content outside a `List` the left and right edges that the groups of a list have in the same place. Those
    /// differ between an iPhone, an iPad, an iPhone Duo, a sheet and a column. Rules: Layout.spec.md.
    public func pageMargins() -> some View {
        modifier(PageMargins(placement: nil, fillsPlace: false))
    }

    /// The same for a bar, which is as wide as the list below it: with something beside that list, its edges are those of
    /// the cards as well.
    func pageMarginsOfBar() -> some View {
        frame(maxWidth: .infinity).modifier(PageMargins(placement: nil, fillsPlace: true))
    }

    /// The same edges for a horizontal `ScrollView`: its content starts there and still scrolls to the edge of the
    /// screen. On an iPhone Duo it ends before the column with the clock and the buttons.
    @ViewBuilder public func pageMargins(for placement: ContentMarginPlacement) -> some View {
        let row = modifier(PageMargins(placement: placement, fillsPlace: true))
        if #available(iOS 27.1, *) { row.modifier(EndsAtBars()) } else { row }
    }
}

extension List {
    /// For a list with a `safeAreaBar`, and for one with something beside it on the same page, such as a picture: its
    /// rows stand as far from the edges as those of a list that has the page for itself.
    /// iOS 27 leaves them only 8 or nothing there: with a bar on each side where something else takes room, such as a
    /// sidebar, or the camera of a turned iPhone, and without a bar on the side of the picture. `segmentedBar` and
    /// `filterBar` do this by themselves. Write it directly behind the list. Rules: Layout.spec.md.
    @MainActor public func columnMargins() -> some View {
        modifier(CardMargins())
    }
}

/// Gives the rows of a list the margins that iOS forgets as soon as the list has a bar or begins in the middle of a
/// page, with cards and without. Rules: Layout.spec.md.
struct CardMargins: ViewModifier {
    /// Nothing until the list has its rows. Before, a list was taken for one with cards so long, and on an open iPhone
    /// Duo the lines of one without cards kept that margin: they ended 84 too early.
    @State private var rows: ListRows?
    @State private var page: PageAround?
    @State private var safeArea = EdgeInsets()

    func body(content: Content) -> some View {
        let added = EdgeInsets(top: 0, leading: missing(\.leading), bottom: 0, trailing: missing(\.trailing))
        let before = rows
        content
            .safeAreaPadding(.leading, added.leading)
            .safeAreaPadding(.trailing, added.trailing)
            .contentMargins(.leading, ofCards(\.leading), for: .scrollContent)
            .contentMargins(.trailing, ofCards(\.trailing), for: .scrollContent)
            // In front of the list, so it is asked after the list has put its rows, before anybody sees them.
            .overlay {
                SystemReader(
                    after: safeArea.leading + safeArea.trailing, list: nearestList(to:),
                    read: { rowsOfList(around: $0, before: before, added: added) }, changed: { rows = $0 }
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // Not the upper one: it changes all the time while a large title becomes small.
            .onGeometryChange(for: EdgeInsets.self) { proxy in
                let insets = proxy.safeAreaInsets
                return EdgeInsets(top: 0, leading: insets.leading, bottom: 0, trailing: insets.trailing)
            } action: { safeArea = $0 }
            .background { SystemReader(read: pageAround, changed: { page = $0 }).accessibilityHidden(true) }
    }

    /// Cards count it from the edge of the list, which lies below the sidebar or the camera. `nil` is what iOS does: it
    /// is right where nothing takes room, and in a sidebar, which has other margins than a page.
    private func ofCards(_ side: KeyPath<EdgeInsets, CGFloat>) -> CGFloat? {
        guard rows?.style == .insetGrouped, let margin = forgotten(side) else { return nil }
        return safeArea[keyPath: side] + margin
    }

    /// What iOS leaves too little beside rows without a card. As a margin of the content it would move the lines below
    /// the rows twice at the end.
    private func missing(_ side: KeyPath<EdgeInsets, CGFloat>) -> CGFloat {
        guard let rows, rows.style != .insetGrouped, !rows.style.isSidebar else { return 0 }
        guard let margin = forgotten(side) else { return 0 }
        return max(0, margin - rows.margins[keyPath: side])
    }

    /// The margin of the page on a side where iOS forgets it: something takes room there, or the list ends before the
    /// page does.
    private func forgotten(_ side: KeyPath<EdgeInsets, CGFloat>) -> CGFloat? {
        guard let page, safeArea[keyPath: side] > 0 || page.beside[keyPath: side] > 1 else { return nil }
        return page.margin(side)
    }
}

/// What kind of list this is, and what iOS leaves on each side of a row, beside the safe area, as long as nothing is
/// added there.
struct ListRows: Equatable {
    let style: UIListEnvironment
    let margins: EdgeInsets
}

/// What iOS leaves can change with what is added. Asked again and again, on an open iPhone Duo it went from one number
/// to another and back, and the app laid out its page until iOS ended it. So a side where something is added keeps what
/// iOS left there `before`.
@MainActor private func rowsOfList(around view: UIView, before: ListRows?, added: EdgeInsets) -> ListRows? {
    guard let list = nearestList(to: view) else { return nil }
    // A list can have nothing but the title of a group: an `ItemHeader` is one.
    let titles = list.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader)
    let rows = list.visibleCells.isEmpty ? titles.compactMap { $0 as? UICollectionViewCell } : list.visibleCells
    guard let style = rows.first?.listStyle else { return nil }
    // As most of them have it. A row can have insets of its own, and they come in no order.
    func margin(_ side: KeyPath<NSDirectionalEdgeInsets, CGFloat>) -> CGFloat {
        rows.map { $0.contentView.directionalLayoutMargins[keyPath: side] }.sorted()[(rows.count - 1) / 2]
    }
    var margins = EdgeInsets(top: 0, leading: margin(\.leading), bottom: 0, trailing: margin(\.trailing))
    if let before, added.leading > 0 { margins.leading = before.margins.leading }
    if let before, added.trailing > 0 { margins.trailing = before.margins.trailing }
    return ListRows(style: style, margins: margins)
}

private extension UIListEnvironment {
    var isSidebar: Bool { self == .sidebar || self == .sidebarPlain }
}

extension UICollectionViewCell {
    /// Nothing while the row does not know it: as soon as the text gets another size it forgets it for a frame. Taken
    /// for a row without a card, it would lose its margins for so long.
    var listStyle: UIListEnvironment? {
        let style = traitCollection.listEnvironment
        return style == .unspecified || style == .none ? nil : style
    }
}

private struct PageAround: Equatable {
    let margins: EdgeInsets
    /// How much of the page lies beside the list, without the safe area.
    let beside: EdgeInsets

    /// Beside its clock an iPhone Duo has none, so beside anything else it is the one of the other side.
    func margin(_ side: KeyPath<EdgeInsets, CGFloat>) -> CGFloat {
        beside[keyPath: side] > 1 ? max(margins.leading, margins.trailing) : margins[keyPath: side]
    }
}

@MainActor private func pageAround(_ view: UIView) -> PageAround? {
    guard let margins = marginsOfScreen(around: view), let page = controller(around: view)?.view else { return nil }
    let (list, free) = (view.convert(view.bounds, to: page), page.bounds.inset(by: page.safeAreaInsets))
    let (left, right) = (list.minX - free.minX, free.maxX - list.maxX)
    let isMirrored = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
    return PageAround(
        margins: margins,
        beside: EdgeInsets(top: 0, leading: isMirrored ? right : left, bottom: 0, trailing: isMirrored ? left : right)
    )
}

private struct PageMargins: ViewModifier {
    let placement: ContentMarginPlacement?
    /// By itself content can be narrower than its place, and then nobody can tell from it what stands beside that.
    let fillsPlace: Bool

    /// Nothing until the screen has told them, and so long it is what iOS puts there by itself.
    @State private var margins: EdgeInsets?

    func body(content: Content) -> some View {
        Group {
            if let placement {
                content
                    .contentMargins(.leading, margins?.leading, for: placement)
                    .contentMargins(.trailing, margins?.trailing, for: placement)
            } else {
                content.padding(.leading, margins?.leading).padding(.trailing, margins?.trailing)
            }
        }
        .background {
            SystemReader(read: { marginsOfContent(around: $0, fillsPlace: fillsPlace) }, changed: { margins = $0 })
                .accessibilityHidden(true)
        }
    }
}

/// What stands beside content is asked of the scroll view that it is in, or of the content when it fills its place.
@MainActor private func marginsOfContent(around view: UIView, fillsPlace: Bool) -> EdgeInsets? {
    var place = view.superview
    while let current = place, !(current is UIScrollView) { place = current.superview }
    guard let area = place ?? (fillsPlace ? view : nil) else { return marginsOfScreen(around: view) }
    guard let page = pageAround(area) else { return nil }
    return EdgeInsets(top: 0, leading: page.margin(\.leading), bottom: 0, trailing: page.margin(\.trailing))
}

/// By itself iOS scrolls a row below its clock and its buttons at the side, and they cover the words. Apple wants
/// 「scrollable content stays inset」: https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo
@available(iOS 27.1, *)
private struct EndsAtBars: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var bars
    @Environment(\.pixelLength) private var pixel

    func body(content: Content) -> some View {
        // A scroll view goes below them only where it touches them: `testFiltersEndBeforeTheClock`.
        content
            .padding(.leading, bars == .leading ? pixel : 0)
            .padding(.trailing, bars == .trailing ? pixel : 0)
    }
}

/// `scenePadding` is 16 on an iPad and an open iPhone Duo as well, where a list has 20. A list takes its margins from
/// the view controller around it, and so does this.
@MainActor private func marginsOfScreen(around view: UIView) -> EdgeInsets? {
    guard let system = controller(around: view)?.systemMinimumLayoutMargins else { return nil }
    return EdgeInsets(top: 0, leading: system.leading, bottom: 0, trailing: system.trailing)
}

@MainActor private func controller(around view: UIView) -> UIViewController? {
    var responder = view.next
    while let current = responder, !(current is UIViewController) { responder = current.next }
    return responder as? UIViewController
}

@MainActor func traceOfCells(_ view: UIView) -> String {
    guard let list = nearestList(to: view) else { return "no list" }
    func say(_ views: [UIView]) -> String {
        views.map { "\($0.traitCollection.listEnvironment.rawValue)/\($0.traitCollection.preferredContentSizeCategory.rawValue.dropFirst(25))/\(Int($0.frame.minX)),\(Int($0.frame.minY)),\(Int($0.frame.width))" }
            .joined(separator: " ")
    }
    let titles = list.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader)
    return "list \(list.traitCollection.listEnvironment.rawValue) cells \(say(list.visibleCells)) titles \(say(titles))"
}
