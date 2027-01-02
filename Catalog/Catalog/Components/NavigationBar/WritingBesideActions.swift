import AppDesignSystem
import SwiftUI

/// A page with a way back, 分享 and 更多 while somebody writes on it. Beside its keyboard a folded iPhone Duo has room for
/// three buttons, and for two when 「格式」 stands above the keyboard. The checkmark goes into 更多 last.
struct WritingBesideActions: View {
    let hasFormat: Bool
    @State private var path = ["天文望遠鏡"]

    var body: some View {
        NavigationStack(path: $path) {
            List(SampleData.equipment) { item in
                NavigationLink(value: item.name) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .navigationDestination(for: String.self) { NotePage(title: $0, hasFormat: hasFormat) }
        }
    }
}

private struct NotePage: View {
    let title: String
    let hasFormat: Bool
    @State private var note = "還的時候把腳架擦乾淨。"
    @State private var steps = AttributedString("取件時跟櫃台一起檢查一遍。")
    @FocusState private var isWriting: Bool

    var body: some View {
        List {
            Section("備註") {
                if hasFormat {
                    RichTextEditor("備註", text: $steps).focused($isWriting)
                } else {
                    TextField("備註", text: $note, axis: .vertical)
                        .accessibilityLabel("備註")
                        .focused($isWriting)
                        .staysInSight()
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { ShareLink(item: title) }
            MoreMenu {
                Button("複製", systemImage: "plus.square.on.square") {}
                Button("搬移⋯", systemImage: "folder") {}
                Button("回報損壞⋯", systemImage: "exclamationmark.bubble") {}
            }
            if isWriting {
                if #available(iOS 27, *) { done.visibilityPriority(.high) } else { done }
            }
        }
        .task { isWriting = true }
    }

    private var done: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("完成", systemImage: "checkmark", role: .confirm) { isWriting = false }
        }
    }
}
