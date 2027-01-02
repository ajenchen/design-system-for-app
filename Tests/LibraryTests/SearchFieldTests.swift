import SwiftUI
import XCTest

/// What iOS shows of a search by itself, and what has to be written for it.
@MainActor
final class SearchFieldTests: XCTestCase {
    /// A search tab shows no field on iPhone unless `searchable` says where: iOS keeps one that is as wide as the page and
    /// has no height. As soon as iOS shows it by itself this fails: then the place goes, and its line in TabBar.spec.md.
    func testSearchTabNeedsAPlaceForItsField() throws {
        for (place, count) in [(SearchTab.Place.drawer, 1), (.automatic, 0), (.tabs, 0)] {
            let places = Places(), shown = try Shown(SearchTab(place: place, places: places))
            defer { shown.close() }
            XCTAssertTrue(Shown.waits { places.frames["words"] != nil }, "\(place): the tab did not open")
            Shown.wait(1)
            let fields = shown.all(UISearchTextField.self)
            XCTAssertEqual(fields.filter { isSeen($0, in: shown.window) }.count, count, "\(place): \(fields)")
        }
    }

    /// Where the scopes are segments above the list, `searchScopes` has none: Search.spec.md. Then it takes no room either.
    func testScopesWithoutOneTakeNoRoom() throws {
        let without = try topOfList(scopes: nil)
        XCTAssertGreaterThan(try topOfList(scopes: 2), without + 20, "Two take no room either, so this proves nothing")
        XCTAssertEqual(try topOfList(scopes: 0), without, accuracy: 0.5)
    }

    private func topOfList(scopes: Int?) throws -> CGFloat {
        let places = Places(), shown = try Shown(ScopedSearch(scopes: scopes, places: places))
        defer { shown.close() }
        XCTAssertTrue(Shown.waits { shown.all(UISearchTextField.self).contains(where: \.isFirstResponder) }, "No search")
        Shown.wait(1)
        return try XCTUnwrap(places.frames["row"]).minY
    }

    private func isSeen(_ view: UIView, in window: UIWindow) -> Bool {
        let isShown = sequence(first: view, next: \.superview).allSatisfy { !$0.isHidden && $0.alpha > 0.01 }
        let isLarge = view.bounds.width > 44 && view.bounds.height > 20
        return isShown && isLarge && window.bounds.contains(view.convert(view.bounds, to: window))
    }
}

/// The search tab is chosen a moment after the page is there, as people do it.
private struct SearchTab: View {
    enum Place { case drawer, automatic, tabs }

    let place: Place
    let places: Places
    @State private var chosen = "equipment"
    @State private var query = ""

    var body: some View {
        if place == .tabs { tabs.searchable(text: $query) } else { tabs }
    }

    private var tabs: some View {
        TabView(selection: $chosen) {
            Tab("器材", systemImage: "shippingbox", value: "equipment") { Text("三腳架") }
            Tab(value: "search", role: .search) { NavigationStack { page } }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            chosen = "search"
        }
    }

    @ViewBuilder private var page: some View {
        switch place {
        case .drawer: words.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        case .automatic: words.searchable(text: $query)
        case .tabs: words
        }
    }

    private var words: some View {
        List { Text("常找的").told("words", to: places) }.navigationTitle("搜尋")
    }
}

private struct ScopedSearch: View {
    let scopes: Int?
    let places: Places
    @State private var query = ""
    @State private var scope = 0
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            if let scopes {
                list.searchScopes($scope, activation: .onSearchPresentation) {
                    if scopes > 0 { ForEach(0..<scopes, id: \.self) { Text("第\($0)種").tag($0) } }
                }
            } else {
                list
            }
        }
        .task {
            // A field that is not on the screen yet cannot be opened.
            try? await Task.sleep(for: .milliseconds(200))
            isSearching = true
        }
    }

    private var list: some View {
        List { Text("投影機").told("row", to: places) }
            .navigationTitle("器材")
            .searchable(text: $query, isPresented: $isSearching)
    }
}
