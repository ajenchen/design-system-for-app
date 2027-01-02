import SwiftUI

/// Choose one or more people. It is a `SelectionList` whose rows are people. Rules: PeoplePicker.spec.md.
public struct PeoplePicker: View {
    private enum Selection {
        case one(Binding<PersonItem?>, none: String?)
        case several(Binding<[PersonItem]>, limit: Int?)
    }

    private enum Directory {
        case people([PersonItem])
        case search(@MainActor (String) async throws -> [PersonItem])
    }

    private let selection: Selection
    private let directory: Directory
    private let suggestions: [PersonItem]
    private let isEnabled: (PersonItem) -> Bool
    private var first: AnyView?
    /// Whoever is chosen and could be missing from the people or from the suggestions of a server. They keep their place,
    /// also when they are taken back.
    @State private var kept: [PersonItem]

    /// Choose any number of people who are already here.
    /// - Parameters:
    ///   - selection: In the order in which they were chosen.
    ///   - suggestions: The ones people most likely look for, themselves first.
    ///   - isEnabled: Who can be chosen.
    public init(
        _ people: [PersonItem],
        selection: Binding<[PersonItem]>,
        suggestions: [PersonItem] = [],
        limit: Int? = nil,
        isEnabled: @escaping (PersonItem) -> Bool = { _ in true }
    ) {
        self.init(.several(selection, limit: limit), .people(people), suggestions, isEnabled)
    }

    /// Choose one person who is already here.
    /// - Parameter none: The first choice, for something that may belong to nobody: 「無」.
    public init(
        _ people: [PersonItem],
        selection: Binding<PersonItem?>,
        none: LocalizedStringResource? = nil,
        suggestions: [PersonItem] = [],
        isEnabled: @escaping (PersonItem) -> Bool = { _ in true }
    ) {
        self.init(.one(selection, none: none.map { String(localized: $0) }), .people(people), suggestions, isEnabled)
    }

    /// Choose any number of people whom a server looks for.
    /// - Parameter search: Asked while people type. Without `suggestions` it is asked with an empty text first.
    public init(
        selection: Binding<[PersonItem]>,
        suggestions: [PersonItem] = [],
        limit: Int? = nil,
        isEnabled: @escaping (PersonItem) -> Bool = { _ in true },
        search: @escaping @MainActor (String) async throws -> [PersonItem]
    ) {
        self.init(.several(selection, limit: limit), .search(search), suggestions, isEnabled)
    }

    /// Choose one person whom a server looks for.
    public init(
        selection: Binding<PersonItem?>,
        none: LocalizedStringResource? = nil,
        suggestions: [PersonItem] = [],
        isEnabled: @escaping (PersonItem) -> Bool = { _ in true },
        search: @escaping @MainActor (String) async throws -> [PersonItem]
    ) {
        self.init(.one(selection, none: none.map { String(localized: $0) }), .search(search), suggestions, isEnabled)
    }

    private init(
        _ selection: Selection,
        _ directory: Directory,
        _ suggestions: [PersonItem],
        _ isEnabled: @escaping (PersonItem) -> Bool
    ) {
        self.selection = selection
        self.directory = directory
        self.suggestions = suggestions
        self.isEnabled = isEnabled
        _kept = State(initialValue: {
            switch selection {
            case .one(let person, _): person.wrappedValue.map { [$0] } ?? []
            case .several(let people, _): people.wrappedValue
            }
        }())
    }

    public var body: some View {
        SelectionList(from: source, choices: choices, look: .contacts, row: { PersonRow(person: $0) })
            .starting(with: first)
    }

    /// A section above the people, for the parts of the library that build on this list.
    func starting(with first: some View) -> Self {
        var picker = self
        picker.first = AnyView(first)
        return picker
    }

    private var source: SelectionSource<PersonItem> {
        switch directory {
        case .people(let people):
            let first = missing(from: suggestions + people) + suggestions
            let others = people.filter { person in !first.contains { $0.id == person.id } }
            let title = first.isEmpty ? nil : word("其他人", in: "PeoplePicker")
            return .sections([SelectionSection(word("建議"), first), SelectionSection(title, others)]) { person, text in
                person.name.localizedStandardContains(text) || person.subtitle?.localizedStandardContains(text) == true
            }
        case .search(let search):
            return .search { text in
                guard text.isEmpty else { return [SelectionSection(try await search(text))] }
                let suggested = try await (suggestions.isEmpty ? search(text) : suggestions)
                // A list that is not complete says so with its title.
                return [SelectionSection(word("建議"), missing(from: suggested) + suggested)]
            }
        }
    }

    /// Whoever is chosen stands before the suggestions, and not in their place.
    private func missing(from people: [PersonItem]) -> [PersonItem] {
        kept.filter { person in !people.contains { $0.id == person.id } }
    }

    private var choices: SelectionChoices<PersonItem> {
        switch selection {
        case .one(let person, let none):
            SelectionChoices(
                chosen: person.wrappedValue.map { [$0.id] } ?? [],
                takesOne: true,
                none: none,
                isEnabled: isEnabled,
                choose: {
                    person.wrappedValue = $0
                    keep($0)
                },
                chooseNone: { person.wrappedValue = nil }
            )
        case .several(let people, let limit):
            SelectionChoices(
                chosen: Set(people.wrappedValue.map(\.id)),
                limit: limit,
                most: limit.map { word("選取最多\($0)位。", in: "PeoplePicker") },
                isEnabled: isEnabled,
                choose: { person in
                    if people.wrappedValue.contains(where: { $0.id == person.id }) {
                        people.wrappedValue.removeAll { $0.id == person.id }
                    } else {
                        people.wrappedValue.append(person)
                        keep(person)
                    }
                }
            )
        }
    }

    /// Who was found with a search is still there when the text is gone.
    private func keep(_ person: PersonItem) {
        if !kept.contains(where: { $0.id == person.id }) { kept.append(person) }
    }
}
