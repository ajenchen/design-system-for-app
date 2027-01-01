import AppDesignSystem
import SwiftUI

/// Every control that iOS draws as a grey button while it is off and filled while it is on, in each place where a page
/// has one. All that are off need the same grey, or people take one of them for the one that is on.
struct GreyButtonsPage: View {
    /// In the left column iOS gives a list a white ground without cards.
    var isInColumn = false

    @State private var isOn = false

    var body: some View {
        if isInColumn {
            NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: .constant(.sidebar)) {
                page
            } detail: {
                Text("未選取器材")
            }
        } else {
            NavigationStack { page }
        }
    }

    private var page: some View {
        List {
            Section("一列裡") { ScrollView(.horizontal) { HStack { kinds } } }
        }
        .safeAreaBar(edge: .bottom) { ScrollView(.horizontal) { buttons } }
        .safeAreaBar(edge: .top) {
            VStack(alignment: .leading) {
                // All five in a row are wider than a column.
                ScrollView(.horizontal) { HStack { kinds } }
                ScrollView(.horizontal) { HStack { kinds }.menuStyle(.button) }
                ScrollView(.horizontal) { repairs }
            }
        }
        .filterBar {
            Toggle("八", isOn: $isOn)
            FilterButton(isOn: isOn) {}
            kinds
        }
        .navigationTitle("灰底的按鈕")
    }

    @ViewBuilder private var kinds: some View {
        Ours.filterMenu("一", nil)
        Menu("二") { Button("東館櫃台") {} }.buttonStyle(.bordered)
        Menu { Button("東館櫃台") {} } label: { Text("三").foregroundStyle(Color.primary) }.buttonStyle(.bordered)
        Menu { Button("東館櫃台") {} } label: {
            Text("四 \(Text(Image(systemName: "chevron.down")).font(.footnote))")
        }
        .buttonStyle(.bordered)
        Menu("五") { Button("東館櫃台") {} }.buttonStyle(.bordered).accessibilityValue("")
        Menu("六") { Button("東館櫃台") {} }.buttonStyle(.bordered).tint(.primary)
        Toggle("七", isOn: $isOn).toggleStyle(.button).buttonStyle(.bordered)
    }

    /// What can give all of them the same grey.
    private var repairs: some View {
        HStack {
            Group {
                Menu("自己的底") { Button("東館櫃台") {} }
                Toggle("自己的底", isOn: $isOn).toggleStyle(.button)
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(.secondarySystemFill), in: .capsule)
            Menu("灰的色調") { Button("東館櫃台") {} }.buttonStyle(.bordered).tint(.gray)
            Menu { Button("東館櫃台") {} } label: { Button("按鈕在裡面") {}.buttonStyle(.bordered) }
        }
    }

    private var buttons: some View {
        HStack {
            Group {
                Toggle("開關", isOn: $isOn).toggleStyle(.button)
                Button("按鈕") {}
                Menu("選單") { Button("東館櫃台") {} }
                Menu("按鈕樣式") { Button("東館櫃台") {} }.menuStyle(.button)
            }
            .buttonStyle(.bordered)
            Menu("開著") { Button("東館櫃台") {} }.buttonStyle(.borderedProminent)
        }
    }
}
