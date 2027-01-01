import SwiftUI

/// Where one rule is put together: how to compare, and what with.
struct FilterConditionPage<Item>: View {
    @Binding var condition: FilterCondition
    let field: FilterField<Item>

    var body: some View {
        page.navigationTitle(field.title)
    }

    @ViewBuilder private var page: some View {
        switch field.kind {
        case .date:
            Form { RelativeDatePicker(field.title, selection: date, isNotSet: isNotSet) }
        case .yesNo:
            Form {
                Picker(field.title, selection: answer) {
                    Text(word("是（回答）", in: "FilterEditor")).tag(true)
                    Text(word("否", in: "FilterEditor")).tag(false)
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
        case .choice, .search, .people:
            if condition.comparison == .notSet {
                Form { comparison }
            } else {
                FilterValues(condition: $condition, field: field, comparison: comparison)
            }
        case .text, .number:
            Form {
                Section {
                    comparison
                    if condition.comparison != .notSet { value }
                }
            }
            // The number keys have none that closes them: `iosfaults-number-keys`.
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private var comparison: some View {
        Picker(word("規則", in: "FilterEditor"), selection: $condition.comparison.animation()) {
            ForEach(field.comparisons, id: \.self) { Text($0.title(for: field)) }
        }
    }

    @ViewBuilder private var value: some View {
        if case .number(let unit, let limits, _) = field.kind {
            let format = NumberWithUnit(number: FloatingPointFormatStyle<Double>(), unit: unit)
            TextField(word("數字", in: "FilterEditor"), value: number, format: format)
                .numberKeys(.decimalPad, canBeNegative: (limits?.lowerBound ?? 0) < 0)
                .accessibilityLabel(field.title)
        } else {
            TextField(word("文字", in: "FilterEditor"), text: text)
                .accessibilityLabel(field.title)
                .clearButton()
        }
    }

    private var text: Binding<String> {
        Binding { if case .text(let text) = condition.value { text } else { "" } } set: { condition.value = .text($0) }
    }

    private var number: Binding<Double?> {
        Binding {
            if case .number(let number) = condition.value { number } else { nil }
        } set: {
            condition.value = $0.map { .number($0) }
        }
    }

    private var date: Binding<DateFilter?> {
        Binding {
            if case .date(let filter) = condition.value { filter } else { nil }
        } set: {
            condition.value = $0.map { .date($0) }
        }
    }

    private var answer: Binding<Bool> {
        Binding { condition.value == .yesNo(true) } set: { condition.value = .yesNo($0) }
    }

    private var isNotSet: Binding<Bool> {
        Binding { condition.comparison == .notSet } set: { condition.comparison = $0 ? .notSet : .equalTo }
    }
}

/// The values of a rule that are chosen from a list, below the choice how to compare.
private struct FilterValues<Item, Comparison: View>: View {
    @Binding var condition: FilterCondition
    let field: FilterField<Item>
    let comparison: Comparison

    @State private var titles: [String: String] = [:]

    var body: some View {
        switch field.kind {
        case .choice(let options, _):
            SelectionList(options, selection: chosen(in: options), row: { Text($0.title) }).starting(with: comparison)
        case .search(let search, _):
            SelectionList(from: .search { try await find($0, search) }, selection: chosen, row: { Text($0.title) })
                .starting(with: comparison)
        case .people(let people, let suggestions, _):
            PeoplePicker(people, selection: chosen(people), suggestions: suggestions).starting(with: comparison)
        case .text, .number, .date, .yesNo:
            EmptyView()
        }
    }

    /// In the order of the options, so that the row does not depend on the order of the taps.
    private func chosen(in options: [FilterOption]) -> Binding<Set<String>> {
        Binding { Set(condition.ids) } set: { ids in
            condition.value = .anyOf(options.map(\.id).filter(ids.contains))
        }
    }

    private func chosen(_ people: [PersonItem]) -> Binding<[PersonItem]> {
        Binding {
            condition.ids.compactMap { id in people.first { $0.id == id } }
        } set: {
            condition.value = .anyOf($0.map(\.id))
        }
    }

    /// What was chosen before stands with the suggestions, because the search may not find it again.
    private func find(
        _ text: String, _ search: FilterOption.Search
    ) async throws -> [SelectionSection<FilterOption>] {
        let found = try await search(text)
        for option in found { titles[option.id] = option.title }
        guard text.isEmpty else { return [SelectionSection(found)] }
        let others = found.filter { !condition.ids.contains($0.id) }
        return [SelectionSection(word("建議"), condition.options + others)]
    }

    private var chosen: Binding<Set<String>> {
        Binding { Set(condition.ids) } set: { ids in
            let known = (condition.titles ?? [:]).merging(titles) { $1 }
            let kept = condition.ids.filter(ids.contains)
            condition.titles = known.filter { ids.contains($0.key) }
            condition.value = .anyOf(kept + ids.subtracting(kept).sorted())
        }
    }
}

extension FilterCondition {
    /// The chosen options of a field whose options a server looks for.
    var options: [FilterOption] { ids.map { FilterOption(titles?[$0] ?? $0, id: $0) } }

    var ids: [String] {
        if case .anyOf(let ids) = value { ids } else { [] }
    }
}
