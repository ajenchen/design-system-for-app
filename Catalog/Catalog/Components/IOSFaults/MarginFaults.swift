import SwiftUI

private struct EquipmentNames: View {
    var hasColumnMargins = false

    var body: some View {
        let list = List(SampleData.equipment) { Text($0.name) }
        if hasColumnMargins { Ours.columnMargins(list) } else { list }
    }
}

struct ListBesideSidebar: View {
    @Environment(\.isOurs) private var isOurs
    @State private var place: Place.ID? = "studio"

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: .constant(.detail)) {
            List(SampleData.places, selection: $place) { Text($0.name) }
                .navigationTitle("取件地點")
        } detail: {
            EquipmentNames(hasColumnMargins: isOurs)
                .navigationTitle("攝影棚")
                .safeAreaBar(edge: .bottom) {
                    Button("預約這裡") {}.buttonStyle(.glassProminent)
                }
        }
    }
}
