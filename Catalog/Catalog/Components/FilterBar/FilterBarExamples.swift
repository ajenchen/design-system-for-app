import AppDesignSystem
import SwiftUI

enum FilterBarExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "on": FilteredEquipment(isAvailable: true, place: SampleData.places[3])
        case "menu": FilteredEquipment()
        case "scrolled": PastLoans()
        case "editor": EquipmentWithEditor()
        case "longest": PastLoans(people: longest, person: longest[0], distance: 0)
        case "several": SeveralPlaces()
        case "trial": ThreeWays()
        default: MissingExample(id: id)
        }
    }

    private static let longest = Volunteers.longest.map { Person(id: $0.id, name: $0.name, team: $0.subtitle ?? "") }
}

private struct FilteredEquipment: View {
    @State var isAvailable = false
    @State var isLong = false
    @State var place: Place?
    /// What else there is, on a page of its own.
    var others: [FilterField<Equipment>] = []
    @State var filter = FilterQuery()
    @State var showsOthers = false
    /// What is open beside the list, where a row opens something.
    var open: Binding<Equipment.ID?>?

    private var found: [Equipment] {
        SampleData.equipment.filter { item in
            (!isAvailable || item.status == .available) && (!isLong || item.longestLoan >= 7)
                && (place == nil || item.place == place) && filter.matches(item, others)
        }
    }

    var body: some View {
        list
        .contentState(
            found.isEmpty ? .empty("沒有符合的器材", systemImage: "line.3.horizontal.decrease") : .ready
        ) {
            Button("移除過濾條件") {
                isAvailable = false
                isLong = false
                place = nil
                filter = FilterQuery()
            }
        }
        .filterBar {
            if !others.isEmpty { FilterButton(isOn: filter.activeCount(in: others) > 0) { showsOthers = true } }
            Toggle("可借用", isOn: $isAvailable)
            FilterMenu("地點", value: place?.name) {
                Picker("地點", selection: $place) {
                    Text("任何").tag(Place?.none)
                    ForEach(SampleData.places) { Text($0.name).tag(Optional($0)) }
                }
            }
            Toggle("一週以上", isOn: $isLong)
        }
        .animation(.default, value: found)
        .sheet(isPresented: $showsOthers) {
            FilterEditor($filter, fields: others)
        }
    }

    @ViewBuilder private var list: some View {
        if let open {
            List(found, selection: open) { item in
                NavigationLink(value: item.id) { EquipmentRow(item: item) }
            }
        } else {
            List(found) { EquipmentRow(item: $0) }
        }
    }
}

private struct SeveralPlaces: View {
    @State private var chosen: Set<Place> = []

    var body: some View {
        List(SampleData.equipment.filter { chosen.isEmpty || chosen.contains($0.place) }) { EquipmentRow(item: $0) }
            .filterBar {
                FilterMenu("地點", value: chosen.isEmpty ? nil : "\(chosen.count)個地點") {
                    ForEach(SampleData.places) { place in
                        Toggle(
                            place.name,
                            isOn: Binding { chosen.contains(place) } set: { _ in chosen.formSymmetricDifference([place]) }
                        )
                    }
                    .menuActionDismissBehavior(.disabled)
                }
            }
    }
}

private struct PastLoans: View {
    var people = SampleData.people
    @State var person: Person?
    /// How far the list is scrolled when it opens.
    var distance = LoanHistory.distance

    @State private var isLong = true

    private struct Loan: Identifiable {
        let item: Equipment
        let person: Person
        var id: String { person.id + item.id }
    }

    private var found: [Loan] {
        people
            .filter { person == nil || $0 == person }
            .flatMap { person in SampleData.equipment.map { Loan(item: $0, person: person) } }
            .filter { !isLong || $0.item.longestLoan >= 5 }
    }

    var body: some View {
        List(found) { loan in
            ItemRow(loan.item.name, subtitle: "\(loan.person.name) · \(loan.item.place.name)") {
                Avatar(.symbol(loan.item.symbol, hue: loan.item.hue), shape: .thing)
            }
        }
        .scrolled(by: distance)
        .filterBar {
            Toggle("五天以上", isOn: $isLong)
            FilterMenu("借用人", value: person?.name) {
                Picker("借用人", selection: $person) {
                    Text("任何").tag(Person?.none)
                    ForEach(people) { Text($0.name).tag(Optional($0)) }
                }
            }
        }
    }
}

private struct EquipmentWithEditor: View {
    private let others: [FilterField<Equipment>] = [
        .yesNo("有說明書", id: "manual") { $0.longestLoan < 14 },
        .number("最長天數", id: "days", unit: "天") { Double($0.longestLoan) },
    ]

    @State private var open: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            FilteredEquipment(isAvailable: true, others: others, open: $open)
                .navigationTitle("器材")
        } detail: {
            if let item = SampleData.equipment.first(where: { $0.id == open }) {
                EquipmentDetail(item: item) { _, _ in }
            } else {
                NoSelection("未選取器材")
            }
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            if width == .regular, open == nil { open = SampleData.equipment.first?.id }
        }
    }
}
