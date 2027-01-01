import AppDesignSystem
import SwiftUI

/// Every control that iOS draws as a grey button while it is off and filled while it is on, in each place where a page
/// has one. All that are off need the same grey, or people take one of them for the one that is on.
struct GreyButtonsPage: View {
    @State private var isOn = false

    var body: some View {
        NavigationStack {
            List {
                Section("一列裡") { ScrollView(.horizontal) { buttons } }
            }
            .safeAreaBar(edge: .bottom) { ScrollView(.horizontal) { buttons } }
            .safeAreaBar(edge: .top) {
                VStack(alignment: .leading) {
                    buttons
                    ScrollView(.horizontal) { buttons }
                    HStack {
                        // What can give a menu the grey of the others.
                        Menu("灰的色調") { Button("東館櫃台") {} }.buttonStyle(.bordered).tint(.gray)
                        Menu("自己的底") { Button("東館櫃台") {} }.buttonStyle(.borderless)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color(.secondarySystemFill), in: .capsule)
                        Menu { Button("東館櫃台") {} } label: { Button("按鈕在裡面") {}.buttonStyle(.bordered) }
                    }
                }
            }
            .filterBar {
                Toggle("開關", isOn: $isOn)
                FilterMenu("選單", value: nil) { Button("東館櫃台") {} }
                Toggle("開著", isOn: .constant(true))
                FilterMenu("選單", value: "圖書室") { Button("東館櫃台") {} }
            }
            .navigationTitle("灰底的按鈕")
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
