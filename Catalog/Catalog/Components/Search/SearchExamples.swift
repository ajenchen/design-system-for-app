import AppDesignSystem
import SwiftUI

enum SearchExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "place": SearchPlace()
        case "start": SearchStart()
        case "scopes": SearchScopes()
        case "scopes-beside": SearchScopesBeside()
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
            .saysHowManyFound(items.map(\.id), isSearching: items.count < SampleData.equipment.count)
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

/// How much of the equipment a search looks at.
private enum Scope: String, CaseIterable, Identifiable {
    case all = "全部"
    case available = "可借用"

    var id: String { rawValue }

    func found(_ query: String) -> [Equipment] {
        SampleData.equipment.filter { $0.matches(query) && (self == .all || $0.status == .available) }
    }
}

private struct SearchScopes: View {
    @State private var query = "機"
    @State private var scope = Scope.all
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            Results(items: scope.found(query), query: query)
                .searchable(text: $query, isPresented: $isSearching, prompt: "搜尋器材")
                .searchScopes($scope, activation: .onSearchPresentation) {
                    ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                }
                // iOS takes the scopes away with the search, and nothing would say why things are missing.
                .onChange(of: isSearching) { if !isSearching { scope = .all } }
        }
    }
}

/// The same beside a page.
private struct SearchScopesBeside: View {
    @State private var query = "機"
    @State private var scope = Scope.all
    @State private var isSearching = false
    @FocusState private var isTyping: Bool
    @State private var opened: Equipment.ID?
    /// What opened by itself beside the list, until somebody taps a row.
    @State private var unasked: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        let found = scope.found(query)
        NavigationSplitView {
            List(found, selection: row) { item in
                NavigationLink(value: item.id) { EquipmentRow(item: item) }
            }
            .contentState(found.isEmpty ? .noSearchResults(query) : .ready)
            .navigationTitle("器材")
            .saysHowManyFound(found.map(\.id), isSearching: found.count < SampleData.equipment.count)
            .searchable(text: $query, isPresented: $isSearching, prompt: "搜尋器材")
            .searchFocused($isTyping)
            .searchScopes($scope, activation: .onSearchPresentation) {
                // iOS makes them wider than the list on an open iPhone Duo and cuts them off: iosfaults-search-scopes
                if width != .regular || height != .regular || UIDevice.current.userInterfaceIdiom != .phone {
                    ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .segmentedBar(
                // There they are segments above the list. A large iPhone on its side is as wide, and low: iosfaults-search-scopes
                isPresented: isSearching && width == .regular && height == .regular
                    && UIDevice.current.userInterfaceIdiom == .phone
            ) {
                Picker("範圍", selection: $scope) { ForEach(Scope.allCases) { Text($0.rawValue).tag($0) } }
            }
            .onChange(of: isSearching) { if !isSearching { scope = .all } }
        } detail: {
            if let item = SampleData.equipment.first(where: { $0.id == opened }) {
                EquipmentFacts(item: item)
            } else {
                NoSelection("未選取器材")
            }
        }
        // NavigationBar.spec.md 「寬螢幕」. The search may have found nothing when there was room beside the list.
        .onChange(of: width, initial: true) { openFirst() }
        .onChange(of: found.isEmpty) { openFirst() }
        .task {
            // A field that is not on the screen yet cannot be opened.
            try? await Task.sleep(for: .milliseconds(100))
            isSearching = true
        }
    }

    private func openFirst() {
        if width == .regular, opened == nil {
            unasked = scope.found(query).first?.id
            opened = unasked
        } else if width == .compact, opened == unasked {
            opened = nil
        }
    }

    /// The open row, as people choose it.
    private var row: Binding<Equipment.ID?> {
        Binding { opened } set: { new in
            // Next to the list the keyboard would cover what was just tapped, also when that is open already.
            isTyping = false
            opened = new
            unasked = nil
        }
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
