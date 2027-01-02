import AppDesignSystem
import SpecRecorder
import SwiftUI

/// A small product made with the library: find a piece of equipment and borrow it.
struct EquipmentLoanApp: View {
    private enum Order: String, CaseIterable, Identifiable {
        case name = "名稱"
        case status = "狀態"

        var id: Self { self }
    }

    @State private var items = SampleData.equipment
    @State private var selection: Equipment.ID?
    /// What opened by itself beside the list, until somebody taps a row or begins something on its page.
    @State private var unasked: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width
    @State private var query = ""
    @FocusState private var isTyping: Bool
    @State private var order = Order.name
    @State private var isAscending = true
    @State private var isAvailable = false
    @State private var place: Place?

    var body: some View {
        NavigationSplitView {
            list
        } detail: {
            NavigationStack {
                if let item = items.first(where: { $0.id == selection }) {
                    EquipmentDetail(item: item, in: $items, begin: { unasked = nil }).id(selection)
                } else {
                    NoSelection("未選取器材")
                }
            }
        }
        // Beside the list the app opens the first one by itself, and a search leaves what is open, as in Contacts:
        // wide-contacts-root, wide-contacts-search. A search or a filter may have left nothing when there was room for it.
        .onChange(of: width, initial: true) { openFirst() }
        .onChange(of: found.isEmpty) { openFirst() }
    }

    /// Where the pages come one after the other, people start with the list: what nobody has asked for closes there.
    private func openFirst() {
        if width == .regular, selection == nil {
            unasked = found.first?.id
            selection = unasked
        } else if width == .compact, selection == unasked {
            selection = nil
        }
    }

    /// The open row, as people choose it.
    private var row: Binding<Equipment.ID?> {
        Binding { selection } set: { new in
            // Next to the list the keyboard would cover what was just tapped, also when that is open already.
            isTyping = false
            selection = new
            unasked = nil
        }
    }

    private var list: some View {
        List(found, selection: row) { item in
            NavigationLink(value: item.id) { EquipmentRow(item: item, showsReturn: true) }
        }
        .contentState(state) {
            if isFiltered { Button("移除過濾條件", action: clearFilters) }
        }
        .filterBar {
            Toggle("可借用", isOn: $isAvailable.animation())
            FilterMenu("取件地點", value: place?.name) {
                Picker("取件地點", selection: $place.animation()) {
                    Text("任何").tag(Place?.none)
                    ForEach(SampleData.places) { Text($0.name).tag(Optional($0)) }
                }
            }
        }
        .navigationTitle("器材借用")
        .saysHowManyFound(found.map(\.id), isSearching: !query.isEmpty)
        .searchable(text: $query, prompt: "搜尋器材")
        .searchFocused($isTyping)
        .toolbar {
            // The order is in 更多, as in Files: files-menu.
            MoreMenu {
                ForEach(Order.allCases) { one in
                    Toggle(isOn: Binding { order == one } set: { _ in withAnimation { choose(one) } }) {
                        Text(one.rawValue)
                        if order == one { Text(isAscending ? "升冪排序" : "降冪排序") }
                    }
                }
            }
        }
    }

    /// Choosing the same order again turns it round, as in Files.
    private func choose(_ new: Order) {
        isAscending = order == new ? !isAscending : true
        order = new
    }

    private var isFiltered: Bool { isAvailable || place != nil }

    private func clearFilters() {
        withAnimation {
            isAvailable = false
            place = nil
        }
    }

    private var found: [Equipment] {
        // The keyboard leaves a space behind a word that it completes.
        let words = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = items.filter { item in
            (!isAvailable || item.status == .available) && (place == nil || item.place == place)
                && (words.isEmpty || item.name.localizedStandardContains(words))
        }
        let ascending = switch order {
        case .name: matching.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .status:
            LoanStatus.allCases.flatMap { status in
                [false, true].flatMap { isBooked in
                    matching.filter { $0.status == status && $0.isBooked == isBooked }
                }
            }
        }
        return isAscending ? ascending : ascending.reversed()
    }

    private var state: ContentState {
        if !found.isEmpty { return .ready }
        if !isFiltered { return .noSearchResults(query) }
        return .empty(
            "沒有符合的器材", systemImage: "line.3.horizontal.decrease", description: "少用幾個過濾條件試試。"
        )
    }
}

/// A piece of equipment, as the examples of the components show it too. The place stands on the page behind the row.
struct EquipmentRow: View {
    let item: Equipment
    /// Below the name stands when a thing has to be back, as in Reminders.
    var showsReturn = false

    var body: some View {
        if showsReturn {
            ItemRow(item.name, subtitle: returnText, tag: item.tag) { picture }
        } else {
            ItemRow(item.name, tag: item.tag) { picture }
        }
    }

    private var picture: Avatar { Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing) }

    private var returnText: String? {
        item.dueDate.map { "\($0.dayText(.numeric, today: SampleData.today))歸還" }
    }
}
