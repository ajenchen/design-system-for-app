import AppDesignSystem
import SwiftUI

/// One list, beside a sidebar where there is room for one: without a bar, as iOS draws it, with every kind of bar, and
/// with something beside it on the same page. The same for a page that is no list.
/// Then the same list in a sheet, opened from a page without a bar and from one with it. `CardMarginsTests` compares
/// where its rows stand; the button goes to the next kind. Rules: 「左右邊距」 in Layout.spec.md.
struct CardMarginsPage: View {
    /// Each kind of row begins with what iOS does alone.
    private enum Kind: String, CaseIterable {
        case cards, cardsWithSegments, cardsWithFilters, cardsWithField, cardsWithNeighbour
        case cardsWithSegmentsWithNeighbour, cardsWithFiltersWithNeighbour
        case plain, plainWithSegments, plainWithFilters, plainWithField, plainWithNeighbour
        case scrolled, scrolledWithNeighbour
        case sheet, sheetWithSegments, sheetInsideWithSegments

        var isSheet: Bool { rawValue.hasPrefix("sheet") }
    }

    @State private var index = 0
    @State private var part = "資料"
    @State private var isAvailable = false
    @State private var text = ""

    private var kind: Kind { Kind.allCases[index % Kind.allCases.count] }

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: .constant(.detail)) {
            List { Text("側欄") }.navigationTitle("側欄")
        } detail: {
            page
                .navigationTitle("器材借用")
                .navigationBarTitleDisplayMode(.inline)
        }
        .id(index)
        .overlay(alignment: .trailing) { if !kind.isSheet { next } }
    }

    private var next: some View {
        Button("下一種") { index += 1 }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("next")
            .accessibilityValue(kind.rawValue)
    }

    private var list: List<Never, some View> {
        List {
            Section { Text("投影機") }
            Section("附件") { Text("延長線") }
        }
    }

    private var sheet: some View {
        NavigationStack {
            list.navigationTitle("借用").navigationBarTitleDisplayMode(.inline)
        }
        .overlay(alignment: .trailing) { next }
    }

    @ViewBuilder private var page: some View {
        // As iOS lists contacts to choose from: `peoplepicker-ios-chosen`.
        let plain = list.listStyle(.plain)
        switch kind {
        case .cards: list
        case .cardsWithSegments: list.segmentedBar { segments }
        case .cardsWithFilters: list.filterBar { Toggle("可借用", isOn: $isAvailable) }
        case .cardsWithField: list.columnMargins().safeAreaBar(edge: .bottom) { field }
        case .cardsWithNeighbour: withNeighbour(list.columnMargins())
        case .cardsWithSegmentsWithNeighbour: withNeighbour(list.segmentedBar { segments })
        case .cardsWithFiltersWithNeighbour: withNeighbour(list.filterBar { Toggle("可借用", isOn: $isAvailable) })
        case .plain: plain
        case .plainWithSegments: plain.segmentedBar { segments }
        case .plainWithFilters: plain.filterBar { Toggle("可借用", isOn: $isAvailable) }
        case .plainWithField: list.columnMargins().listStyle(.plain).safeAreaBar(edge: .bottom) { field }
        case .plainWithNeighbour: withNeighbour(list.columnMargins().listStyle(.plain))
        case .scrolled: scrolled
        case .scrolledWithNeighbour: withNeighbour(scrolled)
        case .sheet: behind.sheet(isPresented: .constant(true)) { sheet }
        case .sheetWithSegments: behind.segmentedBar { segments }.sheet(isPresented: .constant(true)) { sheet }
        case .sheetInsideWithSegments:
            behind
                .sheet(isPresented: .constant(true)) { sheet.contentMargins(.all, nil, for: .scrollContent) }
                .segmentedBar { segments }
        }
    }

    private func withNeighbour(_ list: some View) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: 120).accessibilityElement().accessibilityLabel("旁邊")
            list
        }
    }

    private var scrolled: some View {
        ScrollView {
            VStack {
                ForEach(["投影機", "延長線"], id: \.self) { name in
                    // With its text inside, the element would be as wide as the text.
                    Color.clear.frame(height: 44).accessibilityElement()
                        .accessibilityLabel(name).accessibilityAddTraits(.isStaticText)
                        .overlay { Text(name).accessibilityHidden(true) }
                }
            }
            .pageMargins()
        }
    }

    private var behind: some View { List { Text("三腳架") } }

    private var segments: some View {
        Picker("內容", selection: $part) { ForEach(["資料", "紀錄"], id: \.self) { Text($0).tag($0) } }
    }

    private var field: some View {
        CommentComposer(text: $text) {} buttons: { Button("加入照片", systemImage: "plus") {} }
    }
}
