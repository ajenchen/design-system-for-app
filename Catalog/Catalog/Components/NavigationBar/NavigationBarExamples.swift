import AppDesignSystem
import SwiftUI

enum NavigationBarExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "large-title": FirstScreen()
        case "detail": PushedScreen()
        case "edit-in-place": EditedInPlace()
        case "writing-actions": WritingBesideActions(hasFormat: false)
        case "writing-format": WritingBesideActions(hasFormat: true)
        case "edit-as-a-whole": EditedAsAWhole()
        case "overflow": ManyActions()
        case "overflow-older": ManyActions(isOlder: true)
        case "split": SplitScreen()
        default: MissingExample(id: id)
        }
    }
}

private struct FirstScreen: View {
    @State private var order = EquipmentOrder()

    var body: some View {
        NavigationStack {
            List(order.items) { item in
                NavigationLink {
                    EquipmentFacts(item: item)
                } label: {
                    EquipmentRow(item: item)
                }
            }
            .navigationTitle("器材")
            .toolbar {
                ToolbarItem {
                    Button("登記器材", systemImage: "plus") {}
                }
                ToolbarSpacer(.fixed)
                ToolbarItem {
                    Button("過濾條件", systemImage: "line.3.horizontal.decrease") {}
                }
                MoreMenu { EquipmentOrderMenu(order: $order) }
            }
        }
    }
}

/// Opens at the second level, so that the picture has a back button.
private struct PushedScreen: View {
    @State private var path = [SampleData.equipment[2]]
    @State private var saved: Set<Equipment.ID> = []

    var body: some View {
        NavigationStack(path: $path) {
            List(SampleData.equipment) { item in
                NavigationLink(value: item) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .navigationDestination(for: Equipment.self) { item in
                EquipmentFacts(item: item)
                    .navigationSubtitle(subtitle(of: item))
                    .toolbar {
                        ToolbarItemGroup {
                            Toggle(
                                "喜好項目", systemImage: saved.contains(item.id) ? "star.fill" : "star", isOn: isSaved(item.id)
                            )
                            ShareLink(item: item.name)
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

private struct ManyActions: View {
    /// What iOS 26 shows.
    var isOlder = false
    @State private var path = [SampleData.equipment[6]]
    @State private var asks = false

    var body: some View {
        NavigationStack(path: $path) {
            List(SampleData.equipment) { item in
                NavigationLink(value: item) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .navigationDestination(for: Equipment.self) { item in
                EquipmentFacts(item: item)
                    .toolbar {
                        if #available(iOS 27, *), !isOlder {
                            ToolbarItem {
                                ShareLink(item: item.name)
                            }
                            .visibilityPriority(.high)
                            ToolbarOverflowMenu { MoreActions { asks = true } }
                        } else {
                            ToolbarItemGroup {
                                ShareLink(item: item.name)
                                // What MoreMenu draws before iOS 27: navigationbar-overflow-older.
                                Menu("更多", systemImage: "ellipsis") { MoreActions { asks = true } }
                            }
                        }
                    }
                    .alert("要刪除「\(item.name)」嗎？", isPresented: $asks) {
                        Button("取消", role: .cancel) {}
                        Button("刪除", role: .destructive) {}
                    }
            }
        }
    }
}

private struct MoreActions: View {
    let delete: @MainActor () -> Void

    var body: some View {
        Section {
            Button("複製", systemImage: "plus.square.on.square") {}
            Button("印標籤", systemImage: "printer") {}
        }
        Section {
            Button("刪除", systemImage: "trash", role: .destructive, action: delete)
        }
    }
}

private struct SplitScreen: View {
    @State private var selection: Equipment.ID?
    /// What opened by itself beside the list, until somebody taps a row.
    @State private var unasked: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            List(SampleData.equipment, selection: row) { item in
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
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list: what
        // nobody has asked for closes there.
        .onChange(of: width, initial: true) {
            if width == .regular, selection == nil {
                unasked = SampleData.equipment.first?.id
                selection = unasked
            } else if width == .compact, selection == unasked {
                selection = nil
            }
        }
    }

    /// The open row, as people choose it.
    private var row: Binding<Equipment.ID?> {
        Binding { selection } set: {
            selection = $0
            unasked = nil
        }
    }
}

/// The page of one thing. Search has it beside its list too.
struct EquipmentFacts: View {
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
