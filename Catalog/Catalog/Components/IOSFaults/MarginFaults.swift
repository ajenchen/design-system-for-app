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

struct ListBesidePicture: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                Image(systemName: "binoculars")
                    .font(.largeTitle)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.quaternary)
                    .accessibilityLabel("架好的望遠鏡")
                EquipmentNames(hasColumnMargins: isOurs)
            }
            .navigationTitle("攝影棚")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// A list that is 62 too long for the screen while its title is large. That is a little less than half of this title and
/// the row of controls below it.
struct ListThatComesBack: View {
    @Environment(\.isOurs) private var isOurs
    @State private var scope = "全部"
    @State private var query = ""
    /// The row that makes the list as long as it has to be, on every screen and with every size of text.
    @State private var filling: CGFloat = 60
    @State private var isFilled = false
    @State private var tooLong: CGFloat = 0

    var body: some View {
        NavigationStack {
            Group {
                if isOurs {
                    Ours.segmentedBar(list, isPresented: true, scopes)
                } else {
                    list.safeAreaBar(edge: .top) { scopes.padding(.horizontal).padding(.bottom, 10) }
                }
            }
            .navigationTitle("器材")
            .searchable(text: $query, prompt: "搜尋器材")
        }
    }

    private var scopes: some View {
        Picker("範圍", selection: $scope) {
            ForEach(["全部", "可借用", "借出中"], id: \.self) { Text($0).tag($0) }
        }
        .pickerStyle(.segmented)
    }

    private var list: some View {
        List {
            ForEach(SampleData.equipment.prefix(3)) { Text($0.name) }
            Text(isFilled ? "借出前先檢查一次" : " ").frame(height: filling)
            Text("最後一列")
        }
        .onScrollGeometryChange(for: CGFloat.self) { place in
            place.contentInsets.top + place.contentSize.height + place.contentInsets.bottom - place.containerSize.height
        } action: { tooLong = $1 }
        .task {
            // After iOS has put the title, the row of controls and the search field in their places.
            try? await Task.sleep(for: .seconds(0.7))
            filling = max(20, filling + 62 - tooLong)
            isFilled = true
        }
    }
}
