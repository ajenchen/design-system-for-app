import AppDesignSystem
import SwiftUI

/// Whether the last row of a list comes out from behind the search field of iOS: alone, with a row of controls that is
/// fixed there in every way that iOS has, and in ours. `BelowCardsTests` reads it; the button goes to the next page.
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
        BelowCardsList(tooLong: kind.tooLong, says: $says)
            .navigationTitle("器材借用")
            .navigationBarTitleDisplayMode(kind.way.isSmall ? .inline : .large)
            .modifier(FixedAndSearch(way: kind.way))
    }
}

struct BelowCards {
    /// `bar` and `inset` are put on before the search, `barLast` after it. `margin` and `padding` are a `bar` with more
    /// room below the last row.
    enum Way: String, CaseIterable {
        case plain, plainSmall, plainColumn
        case bar, barSmall, barColumn, barLast, inset, margin, padding
        case filters, filtersColumn, segments
        case below

        var isInColumn: Bool { rawValue.hasSuffix("Column") }
        var isSmall: Bool { rawValue.hasSuffix("Small") }
    }

    let way: Way
    /// How many points of the list lie below the upper edge of the search field. A large title takes 52 more than a
    /// small one.
    let tooLong: CGFloat

    var name: String { "\(way.rawValue)-\(Int(tooLong))" }

    static let all: [BelowCards] = Way.allCases.flatMap { way in
        [15, 40, 90, 500].map { BelowCards(way: way, tooLong: $0) }
    }
}

private struct BelowCardsList: View {
    let tooLong: CGFloat
    @Binding var says: String
    /// The height of the row in the middle, which makes the list as long as it has to be.
    @State private var middle: CGFloat = 60
    @State private var end: CGFloat = 0
    @State private var screen: CGFloat = 0

    var body: some View {
        List {
            Text("投影機")
            Color(.tertiarySystemFill).frame(height: middle)
            Text("最後一列")
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { end = $0 }
        }
        .onGeometryChange(for: CGFloat.self) { list in
            list.size.height + list.safeAreaInsets.top + list.safeAreaInsets.bottom
        } action: { screen = $0 }
        .onScrollGeometryChange(for: String.self) { place in
            let insets = place.contentInsets
            let numbers: [CGFloat] = [
                insets.top, insets.bottom, place.contentSize.height, place.contentOffset.y, place.containerSize.height,
            ]
            return "top, bottom, high, at, of: \(numbers.map { Int($0) })"
        } action: { says = $1 }
        .task {
            // After iOS has put the title, the row of controls and the search field in their places.
            try? await Task.sleep(for: .seconds(0.7))
            // The search field and what is below it take 86. Below its words a row has 15 more.
            middle = max(44, middle + screen - 86 - (end + 15) + tooLong)
        }
    }
}

private struct FixedAndSearch: ViewModifier {
    let way: BelowCards.Way
    @State private var query = ""
    @State private var choice = "全部"
    @State private var isAvailable = false

    func body(content: Content) -> some View {
        switch way {
        case .plain, .plainSmall, .plainColumn: search(content)
        case .bar, .barSmall, .barColumn: search(content.safeAreaBar(edge: .top) { places })
        case .barLast: search(content).safeAreaBar(edge: .top) { places }
        case .inset: search(content.safeAreaInset(edge: .top) { places })
        case .margin:
            search(content.contentMargins(.bottom, 60, for: .scrollContent).safeAreaBar(edge: .top) { places })
        case .padding: search(content.safeAreaPadding(.bottom, 60).safeAreaBar(edge: .top) { places })
        case .filters, .filtersColumn: search(content.filterBar { Toggle("可借用", isOn: $isAvailable) })
        case .segments: search(content.segmentedBar { places })
        case .below: search(content.safeAreaBar(edge: .bottom) { places })
        }
    }

    private func search(_ list: some View) -> some View { list.searchable(text: $query, prompt: "搜尋器材") }

    private var places: some View {
        Picker("地點", selection: $choice) {
            Text("全部").tag("全部")
            Text("可借用").tag("可借用")
        }
        .pickerStyle(.segmented)
    }
}
