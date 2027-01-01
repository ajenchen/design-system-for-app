import AppDesignSystem
import SwiftUI

enum SearchExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "place": SearchPlace()
        case "start": SearchStart()
        case "scopes": SearchScopes()
        case "tokens": SearchTokens()
        case "no-results": SearchPlace(query: "帳篷")
        case "beside": SearchBesideButton(keepsSearch: true)
        case "beside-ios": SearchBesideButton()
        default: MissingExample(id: id)
        }
    }
}

/// What was found, or that nothing was found. Everything that has to do with the search goes after it.
private struct Results: View {
    let items: [Equipment]
    let query: String

    var body: some View {
        List(items) { EquipmentRow(item: $0) }
            .contentState(items.isEmpty ? .noSearchResults(query) : .ready)
            .navigationTitle("器材")
            // That nothing was found says `contentState`.
            .onChange(of: items.map(\.id)) {
                guard !items.isEmpty, items.count < SampleData.equipment.count else { return }
                AccessibilityNotification.Announcement("找到\(items.count)件").post()
            }
    }
}

private struct SearchPlace: View {
    @State var query = ""

    var body: some View {
        NavigationStack {
            Results(items: SampleData.equipment.filter { $0.matches(query) }, query: query)
                .searchable(text: $query, prompt: "搜尋器材")
        }
    }
}

/// A search and a button at the bottom. Without `keepsSearch` nothing says where the search goes: iOS puts it above the
/// list, and only somebody who pulls the list down finds it.
private struct SearchBesideButton: View {
    var keepsSearch = false

    @State private var query = ""

    var body: some View {
        NavigationStack {
            Results(items: SampleData.equipment.filter { $0.matches(query) }, query: query)
                .searchable(text: $query, prompt: "搜尋器材")
                .toolbar {
                    // https://developer.apple.com/documentation/swiftui/defaulttoolbaritem: at the bottom of an iPhone, and
                    // on iPad above the list, where iOS has it.
                    if keepsSearch, UIDevice.current.userInterfaceIdiom == .phone {
                        DefaultToolbarItem(kind: .search, placement: .bottomBar)
                    }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button("登記器材", systemImage: "plus") {}.buttonStyle(.glassProminent)
                    }
                }
        }
    }
}

private struct SearchStart: View {
    @State private var query = ""

    var body: some View {
        NavigationStack {
            Results(items: SampleData.equipment.filter { $0.matches(query) }, query: query)
                .searchable(text: $query, prompt: "搜尋器材")
                .searchSuggestions {
                    if query.isEmpty {
                        Section("建議") {
                            ForEach(["投影機", "望遠鏡"], id: \.self) {
                                Label($0, systemImage: "magnifyingglass").searchCompletion($0)
                            }
                        }
                    }
                }
        }
    }
}

private struct SearchScopes: View {
    private enum Scope: String, CaseIterable, Identifiable {
        case all = "全部"
        case available = "可借用"

        var id: String { rawValue }
    }

    @State private var query = "機"
    @State private var scope = Scope.all
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            Results(items: found, query: query)
                .searchable(text: $query, isPresented: $isSearching, prompt: "搜尋器材")
                .searchScopes($scope, activation: .onSearchPresentation) {
                    ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                }
                // iOS takes the scopes away with the search, and nothing would say why things are missing.
                .onChange(of: isSearching) { if !isSearching { scope = .all } }
        }
    }

    private var found: [Equipment] {
        SampleData.equipment.filter { $0.matches(query) && (scope == .all || $0.status == .available) }
    }
}

private struct SearchTokens: View {
    @State private var query = ""
    @State private var places = [SampleData.places[3]]

    var body: some View {
        NavigationStack {
            Results(items: found, query: query)
                .searchable(text: $query, tokens: $places, prompt: "搜尋器材") {
                    Text($0.name)
                }
                .searchSuggestions {
                    let words = query.searchWords
                    let others = SampleData.places.filter {
                        !words.isEmpty && !places.contains($0) && $0.name.localizedStandardContains(words)
                    }
                    ForEach(others) { Label($0.name, systemImage: "mappin.and.ellipse").searchCompletion($0) }
                }
        }
    }

    private var found: [Equipment] {
        SampleData.equipment.filter { item in
            item.matches(query) && (places.isEmpty || places.contains(item.place))
        }
    }
}

private extension String {
    /// The keyboard leaves a space behind a word that it completes.
    var searchWords: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

private extension Equipment {
    func matches(_ query: String) -> Bool {
        let words = query.searchWords
        return words.isEmpty || name.localizedStandardContains(words)
    }
}
