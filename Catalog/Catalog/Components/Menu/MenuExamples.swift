import AppDesignSystem
import SwiftUI

enum MenuExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "actions": PlaceActions()
        case "choices": SortMenu()
        case "confirm": ConfirmDelete()
        case "long-press", "swipe": RowActions()
        default: MissingExample(id: id)
        }
    }
}

private struct PlaceActions: View {
    @State private var asks = false

    var body: some View {
        List {
            LabeledContent("取件地點", value: "攝影棚")
            LabeledContent("開放時間", value: SampleData.hours(13, 21))
            LabeledContent("最長天數", value: "7天")
        }
        .toolbar {
            MoreMenu {
                Section {
                    Button("編輯", systemImage: "pencil") {}
                    ShareLink(item: "攝影棚")
                    Menu("搬移到", systemImage: "folder") {
                        ForEach(SampleData.places.prefix(5)) { place in
                            Button(place.name) {}
                        }
                    }
                }
                Section {
                    Button("回報損壞⋯", systemImage: "exclamationmark.bubble") {}
                }
                Section {
                    Button("刪除", systemImage: "trash", role: .destructive) { asks = true }
                }
            }
        }
        .alert("要刪除「攝影棚」嗎？", isPresented: $asks) {
            Button("取消", role: .cancel) {}
            Button("刪除", role: .destructive) {}
        }
    }
}

private struct SortMenu: View {
    @State private var order = EquipmentOrder()

    var body: some View {
        List(order.items) { EquipmentRow(item: $0) }
            .toolbar {
                MoreMenu { EquipmentOrderMenu(order: $order) }
            }
    }
}

private struct ConfirmDelete: View {
    @State private var asks = false

    var body: some View {
        List {
            LabeledContent("器材", value: "投影機")
            LabeledContent("取件日", value: SampleData.day(4, .long))
            LabeledContent("歸還日", value: SampleData.day(7, .long))
        }
        .toolbar {
            MoreMenu {
                Button("改日期⋯", systemImage: "calendar") {}
                Button("加入行事曆", systemImage: "calendar.badge.plus") {}
                Section {
                    Button("刪除", systemImage: "trash", role: .destructive) { asks = true }
                }
            }
        }
        .alert("要刪除投影機的預約嗎？", isPresented: $asks) {
            Button("取消", role: .cancel) {}
            Button("刪除預約", role: .destructive) {}
        } message: {
            Text("這個時段會開放給其他人。")
        }
        .task {
            try? await Task.sleep(for: .milliseconds(100))
            asks = true
        }
    }
}

/// What a long press and a swipe do is on the page of the thing too.
private struct RowActions: View {
    @State private var items = SampleData.equipment
    @State private var reminders: Set<Equipment.ID> = []
    @State private var undos: [Undo] = []

    var body: some View {
        List(items) { item in
            NavigationLink { page(item) } label: {
                ItemRow(item.name, subtitle: reminders.contains(item.id) ? "已設提醒" : nil, tag: item.tag) {
                    Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                }
            }
            .contextMenu {
                reminderButton(item)
                ShareLink(item: item.name)
                Section { removeButton(item) }
            }
            .swipeActions(edge: .leading) { reminderButton(item) }
            .swipeActions { removeButton(item) }
        }
        .undoButton($undos)
    }

    private func page(_ item: Equipment) -> some View {
        List {
            LabeledContent("取件地點", value: item.place.name)
            Toggle("提醒我", isOn: Binding { reminders.contains(item.id) } set: { _ in remind(item) })
            Section { LeavingButton { remove(item) } }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ShareLink(item: item.name) }
    }

    private func reminderButton(_ item: Equipment) -> some View {
        let isOn = reminders.contains(item.id)
        return Button(isOn ? "取消提醒" : "提醒我", systemImage: isOn ? "bell.slash" : "bell") { remind(item) }
    }

    private func removeButton(_ item: Equipment) -> some View {
        Button("移除", systemImage: "minus.circle", role: .destructive) { remove(item) }
    }

    private func remind(_ item: Equipment) {
        if reminders.contains(item.id) { reminders.remove(item.id) } else { reminders.insert(item.id) }
    }

    private func remove(_ item: Equipment) {
        let before = items
        withAnimation { items.removeAll { $0.id == item.id } }
        undos.append(Undo("移除") { withAnimation { items = before } })
    }
}

/// Goes back to the list, where the removal can be taken back.
private struct LeavingButton: View {
    let remove: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("移除", role: .destructive) {
            dismiss()
            remove()
        }
    }
}
