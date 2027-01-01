import Foundation

/// Something people can filter by. It also knows where an item keeps the value, so that the same description draws the
/// editor and finds the items.
public struct FilterField<Item>: Identifiable {
    enum Kind {
        case text((Item) -> String?)
        case number(unit: String?, limits: ClosedRange<Double>?, (Item) -> Double?)
        case date((Item) -> Date?)
        case choice([FilterOption], (Item) -> [String])
        case search(FilterOption.Search, (Item) -> [String])
        case people([PersonItem], suggestions: [PersonItem], (Item) -> [String])
        case yesNo((Item) -> Bool)
    }

    /// Saved with the filter, so it has to stay the same.
    public let id: String
    let title: String
    let kind: Kind

    // Every kind comes twice: with a word of the app, which can be translated, and with a text that is data.

    public static func text(
        _ title: LocalizedStringResource, id: String,
        value: @escaping (Item) -> String?
    ) -> Self {
        text(String(localized: title), id: id, value: value)
    }

    @_disfavoredOverload
    public static func text(
        _ title: String, id: String, value: @escaping (Item) -> String?
    ) -> Self {
        Self(id: id, title: title, kind: .text(value))
    }

    /// - Parameters:
    ///   - limits: Which numbers there are. Only with limits that begin below zero do the keys have a minus.
    ///   - unit: Written after the number: 「天」, 「元」.
    public static func number(
        _ title: LocalizedStringResource, id: String, in limits: ClosedRange<Double>? = nil,
        unit: LocalizedStringResource? = nil, value: @escaping (Item) -> Double?
    ) -> Self {
        number(
            String(localized: title), id: id, in: limits, unit: unit.map { String(localized: $0) },
            value: value
        )
    }

    @_disfavoredOverload
    public static func number(
        _ title: String, id: String, in limits: ClosedRange<Double>? = nil, unit: String? = nil,
        value: @escaping (Item) -> Double?
    ) -> Self {
        Self(id: id, title: title, kind: .number(unit: unit, limits: limits, value))
    }

    public static func date(
        _ title: LocalizedStringResource, id: String, value: @escaping (Item) -> Date?
    ) -> Self {
        date(String(localized: title), id: id, value: value)
    }

    @_disfavoredOverload
    public static func date(
        _ title: String, id: String, value: @escaping (Item) -> Date?
    ) -> Self {
        Self(id: id, title: title, kind: .date(value))
    }

    /// For options that fit one screen. More of them, or those of a server, need `search`.
    /// - Parameter value: The ids of the options an item has: none, one or several.
    public static func choice(
        _ title: LocalizedStringResource, id: String, options: [FilterOption],
        value: @escaping (Item) -> [String]
    ) -> Self {
        choice(String(localized: title), id: id, options: options, value: value)
    }

    @_disfavoredOverload
    public static func choice(
        _ title: String, id: String, options: [FilterOption],
        value: @escaping (Item) -> [String]
    ) -> Self {
        Self(id: id, title: title, kind: .choice(options, value))
    }

    /// - Parameters:
    ///   - search: Looks for options on a server. It is asked with an empty text first, for what to suggest.
    ///   - value: The ids of the options an item has: none, one or several.
    public static func choice(
        _ title: LocalizedStringResource, id: String, search: @escaping FilterOption.Search,
        value: @escaping (Item) -> [String]
    ) -> Self {
        choice(String(localized: title), id: id, search: search, value: value)
    }

    @_disfavoredOverload
    public static func choice(
        _ title: String, id: String, search: @escaping FilterOption.Search,
        value: @escaping (Item) -> [String]
    ) -> Self {
        Self(id: id, title: title, kind: .search(search, value))
    }

    /// - Parameters:
    ///   - suggestions: The ones people most likely look for, themselves first.
    ///   - value: The ids of the people an item has: none, one or several.
    public static func people(
        _ title: LocalizedStringResource, id: String, people: [PersonItem],
        suggestions: [PersonItem] = [], value: @escaping (Item) -> [String]
    ) -> Self {
        Self.people(
            String(localized: title), id: id, people: people, suggestions: suggestions,
            value: value
        )
    }

    @_disfavoredOverload
    public static func people(
        _ title: String, id: String, people: [PersonItem],
        suggestions: [PersonItem] = [], value: @escaping (Item) -> [String]
    ) -> Self {
        Self(id: id, title: title, kind: .people(people, suggestions: suggestions, value))
    }

    public static func yesNo(
        _ title: LocalizedStringResource, id: String,
        value: @escaping (Item) -> Bool
    ) -> Self {
        yesNo(String(localized: title), id: id, value: value)
    }

    @_disfavoredOverload
    public static func yesNo(
        _ title: String, id: String, value: @escaping (Item) -> Bool
    ) -> Self {
        Self(id: id, title: title, kind: .yesNo(value))
    }

    /// The first one is the one a new condition starts with.
    var comparisons: [FilterComparison] {
        switch kind {
        case .text: [.contains, .doesNotContain, .equalTo, .notEqualTo, .notSet]
        case .number:
            [
                .equalTo, .notEqualTo, .greaterThan, .greaterThanOrEqualTo, .lessThan, .lessThanOrEqualTo, .notSet,
            ]
        case .date: [.equalTo, .notSet]
        case .choice, .search, .people: [.equalTo, .notEqualTo, .notSet]
        case .yesNo: [.equalTo]
        }
    }

    /// A question has two answers, and both together let everything through.
    var takesSeveralRules: Bool {
        if case .yesNo = kind { false } else { true }
    }

    var hasOptions: Bool {
        switch kind {
        case .choice, .search, .people: true
        case .text, .number, .date, .yesNo: false
        }
    }

    /// Whether the app has not given the options yet. An empty list says nothing about what is gone.
    var waitsForOptions: Bool {
        switch kind {
        case .choice(let options, _): options.isEmpty
        case .people(let people, _, _): people.isEmpty
        case .text, .number, .date, .search, .yesNo: false
        }
    }

    var newCondition: FilterCondition {
        let isQuestion = if case .yesNo = kind { true } else { false }
        return FilterCondition(id, comparisons[0], isQuestion ? .yesNo(true) : nil)
    }
}

public struct FilterOption: Identifiable, Hashable, Sendable {
    public typealias Search = @MainActor (_ text: String) async throws -> [FilterOption]

    public let id: String
    public let title: String

    public init(_ title: LocalizedStringResource, id: String) {
        self.init(String(localized: title), id: id)
    }

    @_disfavoredOverload
    public init(_ title: String, id: String) {
        self.id = id
        self.title = title
    }
}

public extension FilterQuery {
    /// Whether the filter lets an item through. Conditions that are not complete, and those of a field that does not
    /// exist any more, are left out.
    /// - Parameters:
    ///   - today: Only for previews and tests.
    ///   - calendar: The one of the page with its time zone, when it has others than the phone.
    func matches<Item>(
        _ item: Item, _ fields: [FilterField<Item>], today: Date = .now, calendar: Calendar = .current
    ) -> Bool {
        guard isOn else { return true }
        let results = conditionsByField.compactMap { conditions -> Bool? in
            let complete = conditions.filter(\.isComplete)
            guard !complete.isEmpty, let field = fields.first(where: { $0.id == complete[0].field })
            else { return nil }
            return complete.contains { field.matches(item, $0, today: today, calendar: calendar) }
        }
        return results.isEmpty || (match == .all ? !results.contains(false) : results.contains(true))
    }
}

extension FilterField {
    /// Nothing is not equal to something, and does not contain it. Any other comparison needs a value.
    func matches(_ item: Item, _ condition: FilterCondition, today: Date, calendar: Calendar) -> Bool {
        let comparison = condition.comparison
        switch (kind, condition.value) {
        case (.text(let get), let value):
            let text = get(item)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard comparison != .notSet else { return text.isEmpty }
            guard case .text(let entered) = value else { return true }
            let wanted = entered.trimmingCharacters(in: .whitespacesAndNewlines)
            switch comparison {
            case .contains: return text.localizedStandardContains(wanted)
            case .doesNotContain: return !text.localizedStandardContains(wanted)
            case .notEqualTo: return text.localizedCaseInsensitiveCompare(wanted) != .orderedSame
            default: return text.localizedCaseInsensitiveCompare(wanted) == .orderedSame
            }
        case (.number(_, _, let get), let value):
            let number = get(item)
            guard comparison != .notSet else { return number == nil }
            guard case .number(let wanted) = value else { return true }
            guard let number else { return comparison == .notEqualTo }
            switch comparison {
            case .notEqualTo: return number != wanted
            case .greaterThan: return number > wanted
            case .greaterThanOrEqualTo: return number >= wanted
            case .lessThan: return number < wanted
            case .lessThanOrEqualTo: return number <= wanted
            default: return number == wanted
            }
        case (.date(let get), let value):
            let date = get(item)
            guard comparison != .notSet else { return date == nil }
            guard case .date(let wanted) = value else { return true }
            return date.map { wanted.contains($0, today: today, calendar: calendar) } ?? false
        case (.choice(_, let get), let value), (.search(_, let get), let value), (.people(_, _, let get), let value):
            let ids = get(item)
            guard comparison != .notSet else { return ids.isEmpty }
            guard case .anyOf(let wanted) = value else { return true }
            return Set(wanted).isDisjoint(with: ids) == (comparison == .notEqualTo)
        case (.yesNo(let get), let value):
            guard case .yesNo(let wanted) = value else { return true }
            return wanted == get(item)
        }
    }
}
