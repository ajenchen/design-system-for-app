import AppDesignSystem
import SwiftUI

enum NavigationBarExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "large-title": FirstScreen()
        case "detail": PushedScreen()
        case "confirm": FormScreen()
        case "edit-in-place": EditedInPlace()
        case "edit-as-a-whole": EditedAsAWhole()
        case "overflow": ManyActions()
        case "overflow-older": ManyActions(isOlder: true)
        case "split": SplitScreen()
        default: MissingExample(id: id)
        }
    }
}

private struct FirstScreen: View {
    @State private var order = "名稱"

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { item in
                NavigationLink {
                    EquipmentFacts(item: item)
                } label: {
                    EquipmentRow(item: item)
                }
            }
            .navigationTitle("器材")
            .toolbar {
                ToolbarItem {
                    Button("過濾條件", systemImage: "line.3.horizontal.decrease") {}
                }
                MoreMenu {
                    // As in Files: files-menu.
                    Picker("排序", selection: $order) {
                        ForEach(["名稱", "狀態"], id: \.self, content: Text.init)
                    }
                }
                ToolbarSpacer(.fixed)
                ToolbarItem {
                    Button("登記器材", systemImage: "plus") {}
                }
            }
        }
    }
}

/// Opens at the second level, so that the picture has a back button.
private struct PushedScreen: View {
    @State private var path = [SampleData.equipment[2].id]
    @State private var saved: Set<Equipment.ID> = []

    var body: some View {
        NavigationStack(path: $path) {
            List(SampleData.equipment) { item in
                NavigationLink(value: item.id) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .navigationDestination(for: Equipment.ID.self) { id in
                if let item = SampleData.equipment.first(where: { $0.id == id }) {
                    EquipmentFacts(item: item)
                        .navigationSubtitle(subtitle(of: item))
                        .toolbar {
                            ToolbarItemGroup {
                                Toggle(
                                    "喜好項目", systemImage: saved.contains(id) ? "star.fill" : "star", isOn: isSaved(id)
                                )
                                ShareLink(item: item.name)
                            }
                        }
                }
            }
        }
    }

    private func isSaved(_ id: Equipment.ID) -> Binding<Bool> {
        Binding { saved.contains(id) } set: { if $0 { saved.insert(id) } else { saved.remove(id) } }
    }

    private func subtitle(of item: Equipment) -> String {
        item.dueDate.map { $0.dayText(today: SampleData.today) + "歸還" } ?? item.status.rawValue
    }
}

private struct FormScreen: View {
    @State private var name = ""
    @State private var place = SampleData.places[0]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("名稱", text: $name)
                        .accessibilityLabel("名稱")
                    Picker("取件地點", selection: $place) {
                        ForEach(SampleData.places) { Text($0.name).tag($0) }
                    }
                } footer: {
                    Text("名稱會印在器材的標籤上。")
                }
            }
            .navigationTitle("登記器材")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {}
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("登記", systemImage: "checkmark", role: .confirm) {}
                        .disabled(name.isEmpty)
                }
            }
        }
    }
}

private struct ManyActions: View {
    /// What iOS 26 shows.
    var isOlder = false
    @State private var path = [SampleData.equipment[6].id]

    var body: some View {
        NavigationStack(path: $path) {
            List(SampleData.equipment) { item in
                NavigationLink(value: item.id) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .navigationDestination(for: Equipment.ID.self) { id in
                if let item = SampleData.equipment.first(where: { $0.id == id }) {
                    EquipmentFacts(item: item)
                        .toolbar {
                            if #available(iOS 27, *), !isOlder {
                                ToolbarItem {
                                    ShareLink(item: item.name)
                                }
                                .visibilityPriority(.high)
                                ToolbarOverflowMenu { MoreActions() }
                            } else {
                                ToolbarItemGroup {
                                    ShareLink(item: item.name)
                                    // What MoreMenu draws before iOS 27: navigationbar-overflow-older.
                                    Menu("更多", systemImage: "ellipsis") { MoreActions() }
                                }
                            }
                        }
                }
            }
        }
    }
}

private struct MoreActions: View {
    var body: some View {
        Section {
            Button("複製", systemImage: "plus.square.on.square") {}
            Button("印標籤", systemImage: "printer") {}
        }
        Section {
            Button("刪除", systemImage: "trash", role: .destructive) {}
        }
    }
}

private struct SplitScreen: View {
    @State private var selection: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            List(SampleData.equipment, selection: $selection) { item in
                NavigationLink(value: item.id) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .toolbar {
                ToolbarItem {
                    Button("過濾條件", systemImage: "line.3.horizontal.decrease") {}
                }
            }
        } detail: {
            if let item = SampleData.equipment.first(where: { $0.id == selection }) {
                EquipmentFacts(item: item)
                    .toolbar {
                        ToolbarItem {
                            ShareLink(item: item.name)
                        }
                    }
            } else {
                NoSelection("未選取器材")
            }
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            if width == .regular, selection == nil { selection = SampleData.equipment.first?.id }
        }
    }
}

private struct EquipmentFacts: View {
    let item: Equipment

    var body: some View {
        List {
            Section("取件") {
                LabeledContent("地點", value: item.place.name)
                LabeledContent("開放時間", value: item.place.hours)
            }
            Section("借用") {
                LabeledContent("狀態", value: item.status.rawValue)
                LabeledContent("最長天數", value: "\(item.longestLoan)天")
                LabeledContent("歸還日", value: item.dueDate?.dayText(today: SampleData.today) ?? "未設定")
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
