import SwiftUI
import UIKit

/// What a list keeps free above its first group when a row of controls of ours is fixed there, in every place and with
/// every kind of group. `AboveCardsTests` reads it; the button goes to the next page.
struct AboveCardsPage: View {
    @State private var index = 0

    private var kind: AboveCards { AboveCards.all[index % AboveCards.all.count] }

    var body: some View {
        Group {
            switch kind.context {
            case .first: NavigationStack { page }
            case .pushed:
                NavigationStack { NavigationLink("打開") { page }.navigationTitle("上一頁") }
            case .column:
                NavigationSplitView(preferredCompactColumn: .constant(.detail)) {
                    List { Text("側欄") }.navigationTitle("側欄")
                } detail: {
                    NavigationStack { page }
                }
            case .sheet:
                Color.clear.sheet(isPresented: .constant(true)) {
                    NavigationStack { page }.overlay(alignment: .trailing) { next }
                }
            }
        }
        .id(index)
        .overlay(alignment: .trailing) { if kind.context != .sheet { next } }
    }

    private var page: some View {
        AboveCardsList(kind: kind)
            .navigationTitle("器材借用")
            .navigationBarTitleDisplayMode(kind.title)
    }

    private var next: some View {
        Button("下一種") { index += 1 }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("next")
            .accessibilityValue(kind.name)
    }
}

struct AboveCards {
    /// `changing` has a title, and loses it when somebody asks.
    enum Group: String, CaseIterable { case plain, titled, changing }
    enum Context: String { case first, pushed, column, sheet }

    var title = NavigationBarItem.TitleDisplayMode.inline
    var group = Group.plain
    var context = Context.first

    var name: String {
        let size = switch title {
        case .inline: "small"
        case .large: "large"
        default: "automatic"
        }
        return [size, group.rawValue, context.rawValue].joined(separator: "-")
    }

    static let all: [AboveCards] = {
        var all: [AboveCards] = []
        for title in [NavigationBarItem.TitleDisplayMode.inline, .large] {
            for group in Group.allCases { all.append(AboveCards(title: title, group: group)) }
        }
        for context in [Context.pushed, .column, .sheet] {
            for group in [Group.plain, .titled] {
                all.append(AboveCards(title: .automatic, group: group, context: context))
            }
        }
        return all
    }()
}

private struct AboveCardsList: View {
    let kind: AboveCards
    @State private var choice = "全部"

    var body: some View {
        List {
            FirstGroup(kind: kind)
            Section { ScrollView(.horizontal) { Text("三腳架") } }
            Section("手作") { Text("縫紉機") }
            Section { ForEach(1..<20) { Text("木工桌\($0)") } }
        }
        .background { ListProbe() }
        .segmentedBar {
            Picker("地點", selection: $choice) {
                Text("全部").tag("全部")
                Text("可借用").tag("可借用")
            }
        }
    }
}

/// Changes by itself, so the page around it is not made again.
private struct FirstGroup: View {
    let kind: AboveCards
    @State private var hasTitle = true

    var body: some View {
        if kind.group == .plain || !hasTitle {
            Section { Text("投影機") }
        } else {
            Section("攝影") {
                Text("投影機")
                if kind.group == .changing { Button("拿掉標題") { hasTitle = false } }
            }
        }
    }
}

/// Says what UIKit knows about the list, at the moment when somebody asks.
private struct ListProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) {}

    final class Probe: UIView {
        /// Every distance that somebody has seen from the lower edge of the bar to the first thing of the list, and to
        /// the first card, and from the left edge of the list to its cards.
        private var seen: [CGFloat] = []
        private var seenAtSide: [CGFloat] = []
        private var seenOfCard: [CGFloat] = []
        private var clock: CADisplayLink?

        init() {
            super.init(frame: .zero)
            isAccessibilityElement = true
            accessibilityIdentifier = "probe"
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            clock?.invalidate()
            clock = window == nil ? nil : CADisplayLink(target: self, selector: #selector(look))
            clock?.add(to: .main, forMode: .common)
        }

        @objc private func look() {
            guard let list = nearestList(), !list.visibleCells.isEmpty else { return }
            let titles = list.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader)
            let top = list.layer.presentation()?.bounds.minY ?? list.bounds.minY
            func distance(of views: [UIView]) -> CGFloat {
                let all = views.map { ($0.layer.presentation()?.frame ?? $0.frame).minY }
                return ((all.min() ?? 0) - top - list.adjustedContentInset.top).rounded()
            }
            let (first, card) = (distance(of: list.visibleCells + titles), distance(of: list.visibleCells))
            if seen.last != first, seen.count < 40 { seen.append(first) }
            if seenOfCard.last != card, seenOfCard.count < 40 { seenOfCard.append(card) }
            let side = (list.visibleCells.map(\.frame.minX).min() ?? 0).rounded()
            if seenAtSide.last != side, seenAtSide.count < 40 { seenAtSide.append(side) }
        }

        private func nearestList() -> UICollectionView? {
            var above: UIView? = superview
            while let view = above {
                if let found = Self.list(in: view) { return found }
                above = view.superview
            }
            return nil
        }

        override var accessibilityLabel: String? {
            get { says() }
            set {}
        }

        private func says() -> String {
            guard let list = nearestList() else { return "no list" }
            var screens: [UIViewController] = []
            var responder: UIResponder? = list
            while let one = responder {
                if let screen = one as? UIViewController { screens.append(screen) }
                responder = one.next
            }
            let modes = screens.map { screen -> String in
                let name = String(describing: type(of: screen)).prefix(24)
                return "\(name)=\(screen.navigationItem.largeTitleDisplayMode.rawValue)"
            }
            let bar = screens.first?.navigationController?.navigationBar
            let says = [
                "first \(seen.map { Int($0) })", "card \(seenOfCard.map { Int($0) })",
                "side \(seenAtSide.map { Int($0) })",
                "insets \(list.contentInset)", "adjusted \(list.adjustedContentInset)", "safe \(list.safeAreaInsets)",
                "prefersLarge \(bar?.prefersLargeTitles == true)", "bar \(bar?.frame ?? .zero)", "modes \(modes)",
                "environment \(list.visibleCells.first?.traitCollection.listEnvironment.rawValue ?? -1)",
                "parts \(parts(of: list))",
            ]
            return says.joined(separator: " | ")
        }

        private func parts(of list: UICollectionView) -> [String] {
            let page = CGRect(origin: .zero, size: list.bounds.size)
            let parts = list.collectionViewLayout.layoutAttributesForElements(in: page) ?? []
            return parts.sorted { $0.frame.minY < $1.frame.minY }.prefix(4).map { part in
                "\(part.representedElementCategory.rawValue) \(part.representedElementKind ?? "row") \(part.frame)"
            }
        }

        private static func list(in view: UIView) -> UICollectionView? {
            if let list = view as? UICollectionView { return list }
            return view.subviews.lazy.compactMap { list(in: $0) }.first
        }
    }
}
