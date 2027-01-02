import SpecRecorder
import SwiftUI

/// A list to search and to choose from, for a sheet or a pushed screen. One choice has a checkmark at the end of its
/// row; where several are possible, every row begins with a circle. Rules: SelectionList.spec.md.
public struct SelectionList<Item: Identifiable, Row: View>: View {
    private let source: SelectionSource<Item>
    private let choices: SelectionChoices<Item>
    private let prompt: String?
    private let look: SelectionLook
    private let row: (Item) -> Row
    /// What stands above the items until people search.
    private var first: AnyView?

    /// What the server is asked, and how often people wanted to try again.
    private struct Request: Hashable {
        var query = ""
        var attempt = 0
    }

    private enum Answer {
        case found(SelectionSource<Item>.Kind)
        case failed(isOffline: Bool)
    }

    @State private var query = ""
    @State private var attempt = 0
    @State private var answer: (request: Request, answer: Answer)?
    /// The open levels of a tree. `nil` until people open or close one, or choose: then the ones around the chosen items
    /// are open.
    @State private var expanded: Set<Item.ID>?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dismissesAfterChoice) private var dismissesAfterChoice

    init(
        from source: SelectionSource<Item>,
        choices: SelectionChoices<Item>,
        prompt: String? = nil,
        look: SelectionLook = .native,
        row: @escaping (Item) -> Row
    ) {
        self.source = source
        self.choices = choices
        self.prompt = prompt
        self.look = look
        self.row = row
    }

    /// Choose any number of items.
    /// - Parameters:
    ///   - limit: How many can be chosen. At the limit, the rest cannot be chosen and the title bar says why.
    ///   - isEnabled: Which items can be chosen.
    ///   - prompt: What the search field asks for, such as 「搜尋地點」.
    public init(
        from source: SelectionSource<Item>,
        selection: Binding<Set<Item.ID>>,
        limit: Int? = nil,
        prompt: LocalizedStringResource? = nil,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.init(
            from: source, selection: selection, limit: limit, prompt: prompt.map { String(localized: $0) },
            isEnabled: isEnabled, row: row
        )
    }

    @_disfavoredOverload
    public init(
        from source: SelectionSource<Item>,
        selection: Binding<Set<Item.ID>>,
        limit: Int? = nil,
        prompt: String?,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        let choices = SelectionChoices<Item>(
            chosen: selection.wrappedValue, limit: limit, most: limit.map { word("選取最多\($0)個。", in: "SelectionList") },
            isEnabled: isEnabled,
            choose: { item in
                if selection.wrappedValue.remove(item.id) == nil { selection.wrappedValue.insert(item.id) }
            }
        )
        self.init(from: source, choices: choices, prompt: prompt, row: row)
    }

    /// Choose one item. On a pushed page add `dismissesAfterChoice()`.
    /// - Parameter none: The first choice, for something that may stay empty: 「無」. It sets `selection` to `nil`.
    public init(
        from source: SelectionSource<Item>,
        selection: Binding<Item.ID?>,
        none: LocalizedStringResource? = nil,
        prompt: LocalizedStringResource? = nil,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.init(
            from: source, selection: selection, none: none.map { String(localized: $0) },
            prompt: prompt.map { String(localized: $0) }, isEnabled: isEnabled, row: row
        )
    }

    @_disfavoredOverload
    public init(
        from source: SelectionSource<Item>,
        selection: Binding<Item.ID?>,
        none: String? = nil,
        prompt: String?,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        let choices = SelectionChoices<Item>(
            chosen: selection.wrappedValue.map { [$0] } ?? [], takesOne: true, none: none, isEnabled: isEnabled,
            choose: { selection.wrappedValue = $0.id }, chooseNone: { selection.wrappedValue = nil }
        )
        self.init(from: source, choices: choices, prompt: prompt, row: row)
    }

    /// Choose any number of items from one list that is already here.
    /// - Parameter matches: Whether an item has the text that people search for. Without it, there is no search field.
    public init(
        _ items: [Item],
        selection: Binding<Set<Item.ID>>,
        limit: Int? = nil,
        prompt: LocalizedStringResource? = nil,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        matches: SelectionSource<Item>.Matches? = nil,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.init(
            items, selection: selection, limit: limit, prompt: prompt.map { String(localized: $0) },
            isEnabled: isEnabled, matches: matches, row: row
        )
    }

    @_disfavoredOverload
    public init(
        _ items: [Item],
        selection: Binding<Set<Item.ID>>,
        limit: Int? = nil,
        prompt: String?,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        matches: SelectionSource<Item>.Matches? = nil,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.init(
            from: .sections([SelectionSection(items)], matches: matches), selection: selection, limit: limit,
            prompt: prompt, isEnabled: isEnabled, row: row
        )
    }

    /// Choose one item from one list that is already here.
    public init(
        _ items: [Item],
        selection: Binding<Item.ID?>,
        none: LocalizedStringResource? = nil,
        prompt: LocalizedStringResource? = nil,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        matches: SelectionSource<Item>.Matches? = nil,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.init(
            items, selection: selection, none: none.map { String(localized: $0) },
            prompt: prompt.map { String(localized: $0) }, isEnabled: isEnabled, matches: matches, row: row
        )
    }

    @_disfavoredOverload
    public init(
        _ items: [Item],
        selection: Binding<Item.ID?>,
        none: String? = nil,
        prompt: String?,
        isEnabled: @escaping (Item) -> Bool = { _ in true },
        matches: SelectionSource<Item>.Matches? = nil,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.init(
            from: .sections([SelectionSection(items)], matches: matches), selection: selection, none: none,
            prompt: prompt, isEnabled: isEnabled, row: row
        )
    }

    public var body: some View {
        // Whether what was loaded can be searched is known when it is here.
        if canSearch {
            list
                .searchable(text: $query, prompt: prompt.map { Text($0) })
                // The title bar says why no more can be chosen:
                // "In iOS, this will avoid hiding content in the toolbar as it adapts to a search presentation."
                .searchPresentationToolbarBehavior(choices.takesOne ? .automatic : .avoidHidingContent)
        } else {
            list
        }
    }

    private var list: some View {
        let content = content
        return List { rows(content) }
            .styled(as: look)
            // Over the page it would lie on the section above the items. Then it is a row below that one.
            .contentState(showsFirst ? .ready : state(content), retry: { attempt += 1 })
            .limitNote(choices.most)
            // As the page that a `Picker` of iOS pushes. Without it the title is as large as the one of the page before.
            .navigationBarTitleDisplayMode(.inline)
            .task(id: request) { await ask(request) }
    }

    /// A section above the items, for the parts of the library that build on this list.
    func starting(with first: (some View)?) -> Self {
        var list = self
        list.first = first.map { AnyView($0) }
        return list
    }

    // MARK: What to show

    private var canSearch: Bool { (loaded ?? source.kind).canSearch }

    /// What was typed before the list was here counts only where the field stays.
    private var text: String { canSearch ? query.trimmingCharacters(in: .whitespacesAndNewlines) : "" }

    private var showsFirst: Bool { first != nil && text.isEmpty }

    private var request: Request {
        if case .search = source.kind { Request(query: text, attempt: attempt) } else { Request(attempt: attempt) }
    }

    /// The items, once they are here. While people type, those that were found before stay.
    private var loaded: SelectionSource<Item>.Kind? {
        switch (source.kind, answer) {
        case (.sections, _), (.tree, _): source.kind
        case (_, let (_, .found(kind))?): kind
        default: nil
        }
    }

    private var content: SelectionContent<Item> {
        if let loaded {
            if case .search = source.kind {
                let found = loaded.content(for: "", isEnabled: choices.isEnabled)
                guard case .nothingYet = found else { return found }
                return answer?.request != request ? .loading : text.isEmpty ? .nothingYet : .noResults
            }
            return loaded.content(for: text, isEnabled: choices.isEnabled)
        }
        if let answer, answer.request == request, case .failed(let isOffline) = answer.answer {
            return .failed(isOffline: isOffline)
        }
        return .loading
    }

    private func ask(_ request: Request) async {
        guard answer?.request != request else { return }
        do {
            let found: SelectionSource<Item>.Kind
            switch source.kind {
            case .sections, .tree:
                return
            case .load(let load):
                found = try await load().kind
            case .search(let search):
                found = .sections(try await search(request.query), matches: { _, _ in true })
            }
            if !Task.isCancelled { answer = (request, .found(found)) }
        } catch {
            if !Task.isCancelled { answer = (request, .failed(isOffline: error.isOffline)) }
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func rows(_ content: SelectionContent<Item>) -> some View {
        if let first, showsFirst {
            Section { first }
            let reason = state(content)
            if reason != .ready { Section { ContentStateRow(reason, retry: { attempt += 1 }) } }
        }
        switch content {
        case .sections(let sections):
            choiceOfNothing
            ForEach(identified(sections), id: \.id) { entry in
                Section {
                    ForEach(entry.section.items) { item in
                        choice(item)
                            .lineBelow(isLast: item.id == entry.section.items.last?.id, as: look)
                    }
                } header: {
                    if let title = entry.section.title { Text(title).sectionTitle(as: look) }
                } footer: {
                    if let footer = entry.section.footer { Text(footer) }
                }
                .sectionLines(hasTitle: entry.section.title != nil, as: look)
            }
        case .tree(let items, let children):
            choiceOfNothing
            ForEach(items) { item in
                SelectionBranch(item: item, children: children, expanded: openLevels(items, children)) {
                    item, isLevel in
                    // A level that cannot be chosen is there to be opened.
                    if isLevel, !choices.isEnabled(item) { label(of: item) } else { choice(item) }
                }
            }
        case .nothingYet:
            // There is nothing to suggest, and people can still choose nothing.
            if case .search = source.kind { choiceOfNothing }
        case .loading, .failed, .noResults:
            EmptyView()
        }
    }

    @ViewBuilder private var choiceOfNothing: some View {
        if let title = choices.none, text.isEmpty {
            Section {
                SelectionRow(isChosen: choices.chosen.isEmpty, isEnabled: true) {
                    keepLevels()
                    choices.chooseNone()
                    if dismissesAfterChoice { dismiss() }
                } content: {
                    Text(title)
                }
            }
        }
    }

    private struct SectionID: Hashable {
        let title: String?
        /// Which one of those with the same title.
        let number: Int
    }

    /// A section stays the same one when others come and go while people type.
    private func identified(
        _ sections: [SelectionSection<Item>]
    ) -> [(id: SectionID, section: SelectionSection<Item>)] {
        var count: [String?: Int] = [:]
        return sections.map { section in
            let number = count[section.title, default: 0]
            count[section.title] = number + 1
            return (SectionID(title: section.title, number: number), section)
        }
    }

    @ViewBuilder private func label(of item: Item) -> some View {
        if choices.takesOne {
            row(item).labelStyle(OneOfAllLabelStyle(isChosen: choices.chosen.contains(item.id)))
        } else {
            row(item)
        }
    }

    private func choice(_ item: Item) -> some View {
        SelectionRow(
            mark: choices.takesOne ? .checkmark : .circle, isChosen: choices.chosen.contains(item.id),
            isEnabled: choices.canChoose(item)
        ) {
            keepLevels(andOpenTo: choices.chosen.contains(item.id) ? nil : item)
            choices.choose(item)
            if choices.takesOne, dismissesAfterChoice { dismiss() }
        } content: {
            label(of: item)
        }
        // A row of 77 around a picture of 45: `peoplepicker-ios-chosen`.
        .listRowInsets(.vertical, look == .contacts ? SelectionLook.aboveAndBelowPerson : nil)
    }

    private func openLevels(_ items: [Item], _ children: KeyPath<Item, [Item]?>) -> Binding<Set<Item.ID>> {
        Binding { expanded ?? levels(around: choices.chosen, items, children) } set: { expanded = $0 }
    }

    /// Only an arrow closes a level, so what is open stays open when people choose. What was found in a search can be
    /// seen in its level afterwards.
    private func keepLevels(andOpenTo item: Item? = nil) {
        let content = loaded?.content(for: "", isEnabled: choices.isEnabled)
        guard case .tree(let items, let children)? = content else { return }
        let open = expanded ?? levels(around: choices.chosen, items, children)
        expanded = open.union(item.map { levels(around: [$0.id], items, children) } ?? [])
    }

    private func levels(
        around chosen: Set<Item.ID>, _ items: [Item], _ children: KeyPath<Item, [Item]?>
    ) -> Set<Item.ID> {
        items.reduce(into: []) { open, item in
            let inside = item[keyPath: children] ?? []
            let deeper = levels(around: chosen, inside, children)
            open.formUnion(deeper)
            if !deeper.isEmpty || inside.contains(where: { chosen.contains($0.id) }) { open.insert(item.id) }
        }
    }

    // MARK: Around the rows

    private func state(_ content: SelectionContent<Item>) -> ContentState {
        switch content {
        case .sections, .tree: return .ready
        case .loading: return .loading(word("正在載入項目"))
        case .failed(let isOffline): return isOffline ? .offline : .failed(word("無法載入"))
        case .noResults: return .noSearchResults(text)
        case .nothingYet:
            // Only the search field, until people type.
            if case .search = source.kind { return .ready }
            return .empty(word("沒有項目", in: "SelectionList"), systemImage: "tray")
        }
    }
}

public extension View {
    /// Goes back as soon as one item or person is chosen, because nothing is left to do there. Put it on a
    /// `SelectionList` or `PeoplePicker` that is a pushed page, or a sheet without a button to confirm. Lists where
    /// people choose several stay.
    func dismissesAfterChoice() -> some View { environment(\.dismissesAfterChoice, true) }
}

private extension EnvironmentValues {
    @Entry var dismissesAfterChoice = false
}

/// Where people choose one of all, the symbol of that one has the accent colour and the others are grey:
/// `bookmark-folder-places-春季`.
private struct OneOfAllLabelStyle: LabelStyle {
    let isChosen: Bool
    @Environment(\.rowIsAvailable) private var rowIsAvailable

    func makeBody(configuration: Configuration) -> some View {
        Label {
            configuration.title
        } icon: {
            configuration.icon.foregroundStyle(color)
        }
    }

    private var color: AnyShapeStyle {
        guard rowIsAvailable else { return AnyShapeStyle(.tertiary) }
        return isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.systemGray))
    }
}
