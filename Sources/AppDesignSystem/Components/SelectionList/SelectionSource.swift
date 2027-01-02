import SwiftUI

/// Choices that belong together, such as 「最近借過」 and 「其他」.
public struct SelectionSection<Item: Identifiable> {
    public let title: String?
    public let items: [Item]
    public let footer: String?

    /// - Parameter footer: What people have to know about the list, such as that only the first 50 are shown.
    public init(_ title: LocalizedStringResource, _ items: [Item], footer: LocalizedStringResource? = nil) {
        self.init(String(localized: title), items, footer: footer.map { String(localized: $0) })
    }

    @_disfavoredOverload
    public init(_ title: String?, _ items: [Item], footer: String? = nil) {
        self.title = title
        self.items = items
        self.footer = footer
    }

    public init(_ items: [Item], footer: LocalizedStringResource? = nil) {
        self.init(nil, items, footer: footer.map { String(localized: $0) })
    }

    @_disfavoredOverload
    public init(_ items: [Item], footer: String?) {
        self.init(nil, items, footer: footer)
    }
}

/// Where the choices of a `SelectionList` come from.
@MainActor
public struct SelectionSource<Item: Identifiable> {
    public typealias Matches = (_ item: Item, _ text: String) -> Bool

    enum Kind {
        case sections([SelectionSection<Item>], matches: Matches?)
        case tree([Item], children: KeyPath<Item, [Item]?>, title: KeyPath<Item, String>, matches: Matches)
        case load(@MainActor () async throws -> SelectionSource<Item>)
        case search(@MainActor (String) async throws -> [SelectionSection<Item>])
    }

    let kind: Kind

    /// Choices that are already here. An item may be in more than one section; a search shows it once.
    /// - Parameter matches: Without it, there is no search field.
    public static func sections(_ sections: [SelectionSection<Item>], matches: Matches? = nil) -> Self {
        Self(kind: .sections(sections, matches: matches))
    }

    /// Items inside items, such as folders. A search goes through all levels and shows the way to each result.
    /// - Parameter matches: Without it, a search compares the title.
    public static func tree(
        _ items: [Item],
        children: KeyPath<Item, [Item]?>,
        title: KeyPath<Item, String>,
        matches: Matches? = nil
    ) -> Self {
        Self(kind: .tree(
            items, children: children, title: title,
            matches: matches ?? { $0[keyPath: title].localizedStandardContains($1) }
        ))
    }

    /// Choices that have to be fetched once. The list shows that it is loading, and offers to try again.
    public static func load(_ load: @escaping @MainActor () async throws -> Self) -> Self {
        Self(kind: .load(load))
    }

    /// Choices that a server looks for. It is asked with an empty text first, for what to suggest, and again when
    /// people type. What was found before stays until the next answer is here.
    public static func search(
        _ search: @escaping @MainActor (String) async throws -> [SelectionSection<Item>]
    ) -> Self {
        Self(kind: .search(search))
    }
}

/// What the list has to show right now.
enum SelectionContent<Item: Identifiable> {
    case sections([SelectionSection<Item>])
    case tree([Item], children: KeyPath<Item, [Item]?>)
    case loading, noResults
    case failed(isOffline: Bool)
    /// Nothing was typed yet, and there is nothing to suggest.
    case nothingYet
}

extension SelectionSource.Kind {
    var canSearch: Bool {
        if case .sections(_, matches: nil) = self { false } else { true }
    }

    /// - Parameters:
    ///   - query: Empty when the text was already used to get these items.
    ///   - isEnabled: Which items can be chosen.
    func content(for query: String, isEnabled: (Item) -> Bool) -> SelectionContent<Item> {
        switch self {
        case .sections(let sections, let matches):
            var seen: Set<Item.ID> = []
            let found = query.isEmpty ? sections : sections.map { section in
                let items = section.items.filter { matches?($0, query) != false && seen.insert($0.id).inserted }
                return SelectionSection(section.title, items, footer: section.footer)
            }
            let filled = found.filter { !$0.items.isEmpty }
            return filled.isEmpty ? (query.isEmpty ? .nothingYet : .noResults) : .sections(filled)
        case .tree(let items, let children, let title, let matches):
            guard !query.isEmpty else { return items.isEmpty ? .nothingYet : .tree(items, children: children) }
            var found: [SelectionSection<Item>] = []
            // A level that cannot be chosen is only the way to what is inside it.
            func isOnlyWay(_ item: Item) -> Bool { item[keyPath: children] != nil && !isEnabled(item) }
            func search(_ items: [Item], path: [String], isInsideHit: Bool) {
                let isHit = { (item: Item) in isInsideHit || matches(item, query) }
                let hits = items.filter { isHit($0) && !isOnlyWay($0) }
                let way = path.isEmpty ? nil : path.joined(separator: " › ")
                if !hits.isEmpty { found.append(SelectionSection(way, hits)) }
                for item in items {
                    search(
                        item[keyPath: children] ?? [], path: path + [item[keyPath: title]],
                        isInsideHit: isHit(item) && isOnlyWay(item)
                    )
                }
            }
            search(items, path: [], isInsideHit: false)
            return found.isEmpty ? .noResults : .sections(found)
        case .load, .search:
            return .loading
        }
    }
}
