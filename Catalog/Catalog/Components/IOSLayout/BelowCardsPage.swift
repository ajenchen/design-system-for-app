import SwiftUI

/// Whether people can scroll to the last row of a list that is a little too long for the screen: alone, below a row of
/// controls that iOS fixes there, and below ours. `BelowCardsTests` reads it; the button goes to the next page.
struct BelowCardsPage: View {
    @State private var index = 0
    @State private var says = ""

    private var kind: BelowCards { BelowCards.all[index % BelowCards.all.count] }

    var body: some View {
        Group {
            if kind.way.isInColumn {
                NavigationSplitView { page } detail: { Text("未選取器材") }
            } else {
                NavigationStack { page }
            }
        }
        .id(index)
        .overlay(alignment: .trailing) {
            Button("下一種") { index += 1 }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("next")
                .accessibilityValue("\(kind.name) | \(says)")
        }
    }

    private var page: some View {
        BelowCardsList(kind: kind, says: $says)
            .navigationTitle("器材借用")
            .navigationBarTitleDisplayMode(kind.way.isSmall ? .inline : .large)
            .modifier(FixedAndSearch(way: kind.way))
    }
}

struct BelowCards {
    /// `bar` is a row of iOS alone, 44 high. What begins with `filters` or `segments` is ours.
    enum Way: String, CaseIterable {
        case plain, bar, barFree
        case filters, filtersSmall, filtersFree, filtersPlain, filtersColumn, segments

        var isSmall: Bool { rawValue.hasSuffix("Small") }
        /// Without a search field below the list.
        var isFree: Bool { rawValue.hasSuffix("Free") }
        var isPlain: Bool { rawValue.hasSuffix("Plain") }
        var isInColumn: Bool { rawValue.hasSuffix("Column") }

        /// iOS lets a list come back that is too long by less than half of the large title and the bar: 70 here.
        var lengths: [CGFloat] {
            switch self {
            case .plain: [14, 38]
            case .bar: [50, 64, 78]
            case .barFree: [64]
            case .filters: [10, 30, 64, 78]
            case .filtersPlain: [10, 64]
            // An iPhone Duo takes the whole bar away while people scroll down, and it is 58 high. Without it a list
            // that is too long by less fits at once.
            case .filtersSmall: [30, 54, 64]
            case .filtersFree, .filtersColumn, .segments: [64]
            }
        }
    }

    let way: Way
    /// How many points the list is too long for the screen while its title is large.
    let tooLong: CGFloat

    var name: String { "\(way.rawValue)-\(Int(tooLong))" }

    static let all: [BelowCards] = Way.allCases.flatMap { way in
        way.lengths.map { BelowCards(way: way, tooLong: $0) }
    }
}

private struct BelowCardsList: View {
    let kind: BelowCards
    @Binding var says: String
    /// The height of the row in the middle, which makes the list as long as it has to be.
    @State private var middle: CGFloat = 60
    @State private var tooLong: CGFloat = 0

    var body: some View {
        let list = List {
            Text("投影機")
            Color(.tertiarySystemFill).frame(height: middle)
            Text("最後一列")
        }
        Group {
            if kind.way.isPlain { list.listStyle(.plain) } else { list }
        }
        .onScrollGeometryChange(for: [CGFloat].self) { place in
            let insets = place.contentInsets
            return [
                insets.top, insets.bottom, place.contentSize.height, place.contentOffset.y, place.containerSize.height,
            ]
        } action: { _, now in
            tooLong = now[0] + now[1] + now[2] - now[4]
            says = "top, bottom, high, at, of: \(now.map { Int($0) })"
        }
        .task {
            // After iOS has put the title, the row of controls and the search field in their places.
            try? await Task.sleep(for: .seconds(0.7))
            middle = max(20, middle + kind.tooLong - tooLong)
        }
    }
}

private struct FixedAndSearch: ViewModifier {
    let way: BelowCards.Way
    @State private var query = ""
    @State private var choice = "全部"
    @State private var isAvailable = false

    func body(content: Content) -> some View {
        if way.isFree { fixed(content) } else { fixed(content).searchable(text: $query, prompt: "搜尋器材") }
    }

    @ViewBuilder private func fixed(_ list: some View) -> some View {
        switch way {
        case .plain: list
        case .bar, .barFree: list.safeAreaBar(edge: .top) { places.frame(height: 44) }
        case .filters, .filtersSmall, .filtersFree, .filtersPlain, .filtersColumn:
            list.filterBar { Toggle("可借用", isOn: $isAvailable) }
        case .segments: list.segmentedBar { places }
        }
    }

    private var places: some View {
        Picker("地點", selection: $choice) {
            Text("全部").tag("全部")
            Text("可借用").tag("可借用")
        }
        .pickerStyle(.segmented)
    }
}
