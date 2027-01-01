import Foundation

/// The conditions people put together in a `FilterEditor`. Save it, or send it to a server: it can be encoded.
public struct FilterQuery: Hashable, Codable, Sendable {
    public enum Match: String, Codable, Sendable {
        case all, any
    }

    /// Whether it filters at all. Turned off, it keeps its conditions for later.
    public var isOn = true
    /// How the fields go together. Several conditions of one field are always enough one by one: 「可借用」 or 「借出中」.
    public var match: Match
    public var conditions: [FilterCondition]

    public init(match: Match = .all, _ conditions: [FilterCondition] = []) {
        self.match = match
        self.conditions = conditions
    }

    /// `isOn` may be missing in what was saved by hand, or by a server.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isOn = try values.decodeIfPresent(Bool.self, forKey: .isOn) ?? true
        match = try values.decode(Match.self, forKey: .match)
        conditions = try values.decode([FilterCondition].self, forKey: .conditions)
    }

    /// How many conditions filter now: the button that opens the editor is highlighted when it is not 0.
    /// - Parameter fields: The same as in the editor. A condition whose field does not exist any more filters nothing.
    public func activeCount<Item>(in fields: [FilterField<Item>]) -> Int {
        isOn ? existing(in: fields).count(where: \.isComplete) : 0
    }

    /// The conditions whose field still exists. The editor shows no others.
    func existing<Item>(in fields: [FilterField<Item>]) -> [FilterCondition] {
        conditions.filter { condition in fields.contains { $0.id == condition.field } }
    }

    /// The conditions of each field together, in the order in which the fields were added.
    var conditionsByField: [[FilterCondition]] {
        conditions.reduce(into: []) { groups, condition in
            if let index = groups.firstIndex(where: { $0[0].field == condition.field }) {
                groups[index].append(condition)
            } else {
                groups.append([condition])
            }
        }
    }
}

/// One rule: a field, how to compare it, and what with.
public struct FilterCondition: Identifiable, Hashable, Codable, Sendable {
    public enum Value: Hashable, Codable, Sendable {
        case text(String)
        case number(Double)
        case date(DateFilter)
        /// The ids of options or people. One of them is enough.
        case anyOf([String])
        case yesNo(Bool)
    }

    public let id: UUID
    /// The id of a `FilterField`.
    public let field: String
    public var comparison: FilterComparison
    /// `nil` until people fill it in. Until then the condition lets everything through.
    public var value: Value?
    /// The titles of the chosen options by id, for a field whose options a server looks for. They are saved, because
    /// the options are not here when the filter is shown again.
    public var titles: [String: String]?

    public init(
        _ field: String, _ comparison: FilterComparison, _ value: Value? = nil, titles: [String: String]? = nil
    ) {
        id = UUID()
        self.field = field
        self.comparison = comparison
        self.value = value
        self.titles = titles
    }

    var isComplete: Bool {
        guard comparison != .notSet else { return true }
        return switch value {
        case nil: false
        case .text(let text): !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .anyOf(let ids): !ids.isEmpty
        case .number, .date, .yesNo: true
        }
    }
}

/// The same names as the comparators of App Intents, with which Shortcuts filters. They are saved with the filter.
public enum FilterComparison: String, Codable, Sendable {
    case equalTo, notEqualTo
    case contains, doesNotContain
    case greaterThan, greaterThanOrEqualTo
    case lessThan, lessThanOrEqualTo
    /// The item has no value.
    case notSet
}
