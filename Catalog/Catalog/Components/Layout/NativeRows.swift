import AppDesignSystem
import SwiftUI

/// Every kind of row that iOS draws, with a short or a long text. RowsTests puts `.rows(.fromTop)` on them.
struct NativeRows: View {
    let isLong: Bool

    @State private var isOn = true
    @State private var day = "週六"

    private var title: String {
        isLong ? "每個月第一個星期六下午，在活動中心一樓整理所有還回來的器材，缺零件的先記下來" : "整理器材"
    }

    private var subtitle: String { isLong ? title : "週六下午" }

    var body: some View {
        NavigationStack {
            List {
                Label(title, systemImage: "square.and.arrow.up")
                NavigationLink {
                    Text(title)
                } label: {
                    Label(title, systemImage: "calendar")
                }
                Toggle(isOn: $isOn) { Label(title, systemImage: "bell") }
                Toggle(isOn: $isOn) {
                    Text("提醒")
                    Text(subtitle)
                }
                Toggle(title, isOn: $isOn)
                LabeledContent(title, value: "週六")
                LabeledContent {
                    Text("週六")
                } label: {
                    Text("場次")
                    Text(subtitle)
                }
                NavigationLink {
                    Text(title)
                } label: {
                    LabeledContent(title, value: "週六")
                }
                Picker(title, selection: $day) {
                    Text("週六").tag("週六")
                    Text("週日").tag("週日")
                }
                Button(role: .destructive) {} label: { Label(title, systemImage: "trash") }
            }
        }
    }
}

/// What must stay as iOS draws it: the title of a section, the actions of a row, a menu and a toolbar.
struct NativeRowActions: View {
    @State private var isOn = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("投影機", systemImage: "videoprojector")
                        .swipeActions {
                            Button("刪除", systemImage: "trash", role: .destructive) {}
                            Button("提醒", systemImage: "bell") {}.tint(.orange)
                        }
                    Menu {
                        Button("複製", systemImage: "plus.square.on.square") {}
                        Toggle("提醒", systemImage: "bell", isOn: $isOn)
                    } label: {
                        Label("更多", systemImage: "ellipsis")
                    }
                } header: {
                    Label("攝影棚", systemImage: "camera")
                } footer: {
                    Label("週日休館", systemImage: "info.circle")
                }
            }
            .columnMargins()
            .safeAreaBar(edge: .bottom) {
                VStack {
                    Label("可以借3件", systemImage: "shippingbox")
                    Toggle("只看可以借的", isOn: $isOn)
                }
                .pageMargins()
            }
            .toolbar { Button("分享", systemImage: "square.and.arrow.up") {} }
        }
    }
}
