import SwiftUI

/// What iOS draws as a grey button while it is off and filled while it is on, in a bar above the left column of a page.
/// There the grey of iOS itself can be as white as the column, so one of them has a tint.
struct GreyButtonsPage: View {
    @State private var isOn = false

    /// In the left column iOS gives a list a white ground without cards.
    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: .constant(.sidebar)) {
            List { Text("投影機") }
                .safeAreaBar(edge: .top) { ScrollView(.horizontal) { buttons } }
                .navigationTitle("灰底的按鈕")
        } detail: {
            // On iPad the ground of this page shows through the column, so it is the one beside the filters of ours.
            List { Text("未選取器材") }
        }
    }

    private var buttons: some View {
        HStack {
            Group {
                Toggle("開關", isOn: $isOn).toggleStyle(.button)
                Button("按鈕") {}
                Menu("選單") { Button("東館櫃台") {} }
                Menu("灰的色調") { Button("東館櫃台") {} }.tint(.secondary)
            }
            .buttonStyle(.bordered)
            Button("開著") {}.buttonStyle(.borderedProminent)
        }
    }
}
