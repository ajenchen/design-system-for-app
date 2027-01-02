import SwiftUI

/// The conditions of a `FilterEditor` as the next page of a sheet that is already open, because iOS shows one sheet at
/// a time. Whoever opens it gives the title with `navigationTitle`. The `NavigationStack` around it has no path, or a
/// `NavigationPath`. Rules: FilterEditor.spec.md.
public struct FilterPage<Item>: View {
    @Binding private var filter: FilterQuery
    private let fields: [FilterField<Item>]
    private let limit: Int?

    @State private var editMode = EditMode.inactive
    /// The rule that has just been added. Its page opens at once, to be filled in.
    @State private var added: FilterCondition.ID?

    /// - Parameter limit: How many rules there can be in all, when a server takes no more.
    public init(_ filter: Binding<FilterQuery>, fields: [FilterField<Item>], limit: Int? = nil) {
        _filter = filter
        self.fields = fields
        self.limit = limit
    }

    public var body: some View {
        Form {
            if !used.isEmpty {
                Section {
                    Toggle(word("過濾清單", in: "FilterEditor"), isOn: $filter.isOn)
                    // One condition has nothing to be combined with.
                    if used.count > 1 { match }
                }
            }
            ForEach(used) { field in
                FilterCard(
                    field: field, conditions: $filter.conditions, isFirst: field.id == used.first?.id, isFull: isFull
                ) {
                    add(to: field)
                }
            }
            Section {
                NewFilterMenu(fields: fields.filter { field in !used.contains { $0.id == field.id } }) {
                    add(to: $0)
                }
                .disabled(isFull)
            } footer: {
                if let limit { Text(word("最多\(limit)條規則。", in: "FilterEditor")) }
            }
        }
        .environment(\.editMode, $editMode)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: FilterRule.self) { page($0.id) }
        .navigationDestination(item: $added) { page($0) }
        .onChange(of: used.isEmpty) { editMode = .inactive }
    }

    private var match: some View {
        Picker(word("符合", in: "FilterEditor"), selection: $filter.match) {
            Text(word("所有過濾條件", in: "FilterEditor")).tag(FilterQuery.Match.all)
            Text(word("任一過濾條件", in: "FilterEditor")).tag(FilterQuery.Match.any)
        }
    }

    private var isFull: Bool { limit.map { filter.existing(in: fields).count >= $0 } ?? false }

    /// The fields that have a rule, in the order in which they were added.
    private var used: [FilterField<Item>] {
        filter.conditionsByField.compactMap { conditions in fields.first { $0.id == conditions[0].field } }
    }

    private func add(to field: FilterField<Item>) {
        // Whoever taps twice wants one rule: the first tap opens its page.
        guard added == nil else { return }
        let condition = field.newCondition
        withAnimation {
            filter.isOn = true
            filter.conditions.append(condition)
        }
        added = condition.id
    }

    @ViewBuilder private func page(_ id: FilterCondition.ID) -> some View {
        if let condition = $filter.conditions.first(where: { $0.id == id }),
            let field = fields.first(where: { $0.id == condition.wrappedValue.field }) {
            FilterConditionPage(condition: condition, field: field)
        }
    }
}

/// The page of a rule.
struct FilterRule: Hashable {
    let id: FilterCondition.ID
}
