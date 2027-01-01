import AppDesignSystem
import SwiftUI

enum DisclosureGroupExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "places": PlacesWithEquipment()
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
