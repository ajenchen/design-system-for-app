import SwiftUI

/// One field in a card of its own: its name, its rules, and a button for another rule.
struct FilterCard<Item>: View {
    let field: FilterField<Item>
    @Binding var conditions: [FilterCondition]
    /// The first card carries the title of all of them.
    let isFirst: Bool
    /// There cannot be more rules, in whichever card.
    let isFull: Bool
    let add: () -> Void

    @Environment(\.pageCalendar) private var calendar

    var body: some View {
        if isFirst {
            Section {
                rows
            } header: {
                HStack {
                    Text(word("過濾條件", in: "FilterEditor"))
                    Spacer()
                    EditButton().touchTarget()
                }
            } footer: {
                howRulesMatch
            }
        } else {
            Section {
                rows
            } footer: {
                howRulesMatch
            }
        }
    }

    /// 「所有過濾條件」 above is about the cards. Inside a card one rule is enough, and two of them do not make a range.
    @ViewBuilder private var howRulesMatch: some View {
        if rules.count > 1 { Text(word("符合其中一條規則即可。", in: "FilterEditor")) }
    }

    @ViewBuilder private var rows: some View {
        Text(field.title)
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
        ForEach(rules) { rule in
            NavigationLink(value: FilterRule(id: rule.id)) {
                if let values = rule.chosenValues(of: field) {
                    ItemRow(word("快速過濾", in: "FilterEditor"), subtitle: values)
                } else {
                    Text(rule.text(field, calendar: calendar))
                }
            }
            // A long press does what a swipe does: Menu.spec.md.
            .contextMenu {
                Button(word("刪除", in: "FilterEditor"), systemImage: "trash", role: .destructive) { remove([rule.id]) }
            }
        }
        .onDelete { remove($0.map { rules[$0].id }) }
        if field.takesSeveralRules {
            Button(word("加入規則", in: "FilterEditor"), action: add).disabled(isFull)
        }
    }

    private var rules: [FilterCondition] { conditions.filter { $0.field == field.id } }

    private func remove(_ ids: [FilterCondition.ID]) {
        withAnimation { conditions.removeAll { ids.contains($0.id) } }
    }
}

/// Lists the fields that have no rule yet.
struct NewFilterMenu<Item>: View {
    let fields: [FilterField<Item>]
    let add: (FilterField<Item>) -> Void

    var body: some View {
        Menu {
            ForEach(fields) { field in
                Button(field.title) { add(field) }
            }
        } label: {
            HStack {
                // A menu centres the lines of its label.
                Text(word("加入過濾條件", in: "FilterEditor")).multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "plus").accessibilityHidden(true)
            }
            // As high as `rowTouchTarget()` makes the menu: "a button needs a hit region of at least 44x44 pt",
            // https://developer.apple.com/design/human-interface-guidelines/buttons
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
        }
        .rowTouchTarget()
        .disabled(fields.isEmpty)
    }
}
