import AppDesignSystem
import SwiftUI

/// Temporary: does a field that grows with its words become lower again after an iPhone Duo was folded? The first three
/// are iOS alone.
struct FoldTrial: View {
    @State private var name = "驗證碼第二次寄送沒有收到"

    var body: some View {
        NavigationSplitView(preferredCompactColumn: .constant(.detail)) {
            List { Text("工作") }.navigationTitle("會員 app")
        } detail: {
            List {
                Section {} header: { field.accessibilityIdentifier("ios-header").foregroundStyle(.primary) }
                Section {} header: {
                    field.fixedSize(horizontal: false, vertical: true).foregroundStyle(.primary)
                        .accessibilityIdentifier("ios-header-fixed")
                }
                Section {} header: {
                    field.modifier(LinesByWidth()).fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.primary).accessibilityIdentifier("header-lines")
                }
                Section { field.accessibilityIdentifier("ios-row") }
                Section { HStack { Image(systemName: "ladybug"); field.accessibilityIdentifier("ios-beside") } }
                Section { field.modifier(LinesByWidth()).accessibilityIdentifier("lines") }
                Section { field.fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("fixed") }
                Section { NameField("名稱", text: $name).font(.title2.bold()) }
                Section {
                    Text(name).font(.title2.bold()).frame(maxWidth: .infinity, alignment: .leading).hidden()
                        .overlay(alignment: .top) { field.accessibilityIdentifier("words") }
                }
            }
            .navigationTitle("一件工作")
        }
    }

    private var field: some View { TextField("標題", text: $name, axis: .vertical).font(.title2.bold()) }
}

/// Another width is another limit, so iOS asks the field again how high it is.
private struct LinesByWidth: ViewModifier {
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .lineLimit(1...(100 + Int(width)))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
