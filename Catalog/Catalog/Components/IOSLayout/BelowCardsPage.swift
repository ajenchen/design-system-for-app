import AppDesignSystem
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
    /// `bar` is a row of iOS alone with that height, `inset` another way of iOS to put one there. What begins with
    /// `filters` or `segments` is ours.
    enum Way: String, CaseIterable {
        case plain, bar31, bar44, bar100, inset44
        case bar44Small, bar44Free, bar44Plain
        case filters, segments
        case filtersSmall, filtersFree, filtersPlain, filtersColumn

        var bar: CGFloat { CGFloat(Int(rawValue.filter(\.isNumber)) ?? 0) }
        var isSmall: Bool { rawValue.hasSuffix("Small") }
        /// Without a search field below the list.
        var isFree: Bool { rawValue.hasSuffix("Free") }
        var isPlain: Bool { rawValue.hasSuffix("Plain") }
        var isInColumn: Bool { rawValue.hasSuffix("Column") }
        var isOurs: Bool { rawValue.hasPrefix("filters") || rawValue.hasPrefix("segments") }
    }

    let way: Way
    /// How many points the list is too long for the screen while its title is large.
    let tooLong: CGFloat

    var name: String { "\(way.rawValue)-\(Int(tooLong))" }

    static let all: [BelowCards] = Way.allCases.flatMap { way in
        // iOS lets a list come back that is less than half of the large title and the bar too long: 26 on an iPhone.
        let limit = way.bar + 26
        let lengths: [CGFloat] = way.isOurs ? [10, 30, 50, 65, 80, 200] : [limit - 12, limit - 4, limit + 4, limit + 12]
        return lengths.map { BelowCards(way: way, tooLong: $0) }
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
        case .bar31, .bar44, .bar100, .bar44Small, .bar44Free, .bar44Plain:
            list.safeAreaBar(edge: .top) { places.frame(height: way.bar) }
        case .inset44: list.safeAreaInset(edge: .top, spacing: 0) { places.frame(height: way.bar) }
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
