import Foundation

extension FilterComparison {
    /// The name of a rule. What has no value is said with the name of the field.
    func title<Item>(for field: FilterField<Item>) -> String {
        switch self {
        case .equalTo: field.hasOptions ? word("顯示", in: "FilterEditor") : word("是", in: "FilterEditor")
        case .notEqualTo: field.hasOptions ? word("隱藏", in: "FilterEditor") : word("不是", in: "FilterEditor")
        case .contains: word("包含", in: "FilterEditor")
        case .doesNotContain: word("不包含", in: "FilterEditor")
        case .greaterThan: word("大於", in: "FilterEditor")
        case .greaterThanOrEqualTo: word("大於或等於", in: "FilterEditor")
        case .lessThan: word("小於", in: "FilterEditor")
        case .lessThanOrEqualTo: word("小於或等於", in: "FilterEditor")
        case .notSet:
            if case .date = field.kind { word("沒有日期", in: "RelativeDatePicker") }
            else { word("沒有\(field.title)", in: "FilterEditor") }
        }
    }
}

extension FilterCondition {
    /// What stands in the card of the field: 「大於7天」, 「沒有日期」.
    func text<Item>(_ field: FilterField<Item>, calendar: Calendar) -> String {
        guard comparison != .notSet else { return comparison.title(for: field) }
        let missing = word("任何", in: "FilterEditor")
        guard isComplete else { return missing }
        return switch (value, field.kind) {
        case (.text(let text), .text):
            word("\(comparison.title(for: field))\(Self.quoted(text))")
        case (.number(let number), .number(let unit, _, _)):
            word("\(comparison.title(for: field))\(Self.number(number, unit))")
        case (.date(let filter), .date): filter.title(calendar: calendar)
        case (.yesNo(let answer), .yesNo):
            answer ? word("是（回答）", in: "FilterEditor") : word("否", in: "FilterEditor")
        default: missing
        }
    }

    /// 「顯示：「可借用」、「借出中」」, for a field whose values are chosen from a list. `nil` for any other rule.
    func chosenValues<Item>(of field: FilterField<Item>) -> String? {
        guard field.hasOptions, comparison != .notSet else { return nil }
        guard !ids.isEmpty else { return word("任何", in: "FilterEditor") }
        let values = names(in: field)
        return comparison == .equalTo
            ? word("顯示：\(values)", in: "FilterEditor") : word("隱藏：\(values)", in: "FilterEditor")
    }

    /// The names of the chosen options. Those without a name are counted, because they filter too: they are gone, or
    /// the options are still on their way.
    private func names<Item>(in field: FilterField<Item>) -> String {
        let names: [String] = switch field.kind {
        case .choice(let options, _): options.filter { ids.contains($0.id) }.map(\.title)
        case .search: options.map(\.title)
        case .people(let people, _, _): ids.compactMap { id in people.first { $0.id == id }?.name }
        case .text, .number, .date, .yesNo: []
        }
        var parts = names.map(Self.quoted)
        let others = ids.count - names.count
        if others > 0 {
            parts.append(
                field.waitsForOptions
                    ? word("\(others)個項目", in: "FilterEditor") : word("\(others)個已經不在的項目", in: "FilterEditor")
            )
        }
        // Numbers puts the same mark between all of them, where the format of the system ends with 「和」.
        return parts.joined(separator: word("、", in: "FilterEditor"))
    }

    private static func quoted(_ text: String) -> String { word("「\(text)」", in: "FilterEditor") }

    private static func number(_ number: Double, _ unit: String?) -> String {
        NumberWithUnit(number: FloatingPointFormatStyle<Double>(), unit: unit).format(number)
    }
}
