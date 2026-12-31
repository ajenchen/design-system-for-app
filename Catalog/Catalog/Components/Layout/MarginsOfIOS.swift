import SwiftUI

/// Every margin that SwiftUI has for something outside of a list, without a number of ours, above a list and below a
/// large title. The text says which one it is, and where it begins is what iOS gives.
struct MarginsOfIOS: View {
    var body: some View {
        NavigationStack {
            VStack {
                line("padding").padding(.horizontal)
                line("scenePadding").scenePadding(.horizontal)
                line("safeAreaPadding").safeAreaPadding(.horizontal)
                ScrollView { line("contentMargins") }
                    .contentMargins(.horizontal, nil, for: .scrollContent)
                    .fixedSize(horizontal: false, vertical: true)
                List {
                    Text("有底的一列")
                    line("沒有底的一列").listRowInsets(.horizontal, 0).listRowBackground(Color.clear)
                }
            }
            .navigationTitle("器材")
        }
    }

    private func line(_ name: String) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text("右邊")
        }
    }
}
