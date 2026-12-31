import AppDesignSystem
import SwiftUI

enum DisclosureGroupExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "places": PlacesWithEquipment()
        case "sidebar": CollapsibleSidebar()
        default: MissingExample(id: id)
        }
    }
}

private struct PlacesWithEquipment: View {
    /// One is open, so that the picture shows both.
    @State private var opened: Set<Place.ID> = ["studio"]

    private let places = SampleData.places.filter { !Self.equipment(in: $0).isEmpty }

    var body: some View {
        List(places) { place in
            let items = Self.equipment(in: place)
            DisclosureGroup(isExpanded: isOpen(place)) {
                ForEach(items) { item in
                    ItemRow(item.name, tag: item.status.tag) {
                        Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                    }
                }
            } label: {
                LabeledContent(place.name, value: items.count, format: .number)
            }
        }
    }

    private func isOpen(_ place: Place) -> Binding<Bool> {
        Binding {
            opened.contains(place.id)
        } set: { isOpen in
            if isOpen { opened.insert(place.id) } else { opened.remove(place.id) }
        }
    }

    private static func equipment(in place: Place) -> [Equipment] {
        SampleData.equipment.filter { $0.place == place }
    }
}

private struct CollapsibleSidebar: View {
    private enum Group: Hashable {
        case all, place(Place), status(LoanStatus)

        var name: String {
            switch self {
            case .all: "全部器材"
            case .place(let place): place.name
            case .status(let status): status.rawValue
            }
        }

        func has(_ item: Equipment) -> Bool {
            switch self {
            case .all: true
            case .place(let place): item.place == place
            case .status(let status): item.status == status
            }
        }
    }

    @State private var group: Group?
    @State private var showsPlaces = true
    @State private var showsStates = false
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            List(selection: $group) {
                NavigationLink(value: Group.all) { Label(Group.all.name, systemImage: "shippingbox") }
                Section("取件地點", isExpanded: $showsPlaces) {
                    ForEach(SampleData.places) { place in
                        NavigationLink(value: Group.place(place)) {
                            Label(place.name, systemImage: "mappin.and.ellipse")
                        }
                    }
                }
                Section("狀態", isExpanded: $showsStates) {
                    ForEach(LoanStatus.allCases) { status in
                        NavigationLink(value: Group.status(status)) { Text(status.rawValue) }
                    }
                }
            }
            .navigationTitle("器材借用")
        } detail: {
            let shown = group ?? .all
            let items = SampleData.equipment.filter(shown.has)
            List(items) { EquipmentRow(item: $0) }
                .contentState(items.isEmpty ? .empty("這裡沒有器材", systemImage: "shippingbox") : .ready)
                .navigationTitle(shown.name)
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            if width == .regular, group == nil { group = .all }
        }
    }
}
