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
                    Button("分享", systemImage: "square.and.arrow.up") {}
                    Menu("搬移到", systemImage: "folder") {
                        ForEach(SampleData.places.prefix(5)) { place in
                            Button(place.name) {}
                        }
                    }
                }
                Section {
                    Button("回報損壞", systemImage: "exclamationmark.bubble") {}
                }
                Section {
                    Button("刪除", systemImage: "trash", role: .destructive) {}
                }
            }
        }
    }
}

private struct SortMenu: View {
    private enum Order: String, CaseIterable, Identifiable {
        case name = "名稱"
        case place = "取件地點"
        case days = "最長天數"

        var id: String { rawValue }

        func isInOrder(_ first: Equipment, _ second: Equipment) -> Bool {
            switch self {
            case .name: first.name.localizedStandardCompare(second.name) == .orderedAscending
            case .place: first.place.name.localizedStandardCompare(second.place.name) == .orderedAscending
            case .days: first.longestLoan < second.longestLoan
            }
        }
    }

    @State private var order = Order.name
    @State private var isAscending = true

    var body: some View {
        List(items) { EquipmentRow(item: $0) }
            .toolbar {
                MoreMenu {
                    ForEach(Order.allCases) { one in
                        Toggle(isOn: Binding { order == one } set: { _ in choose(one) }) {
                            Text(one.rawValue)
                            if order == one { Text(isAscending ? "升冪排序" : "降冪排序") }
                        }
                    }
                }
            }
    }

    private var items: [Equipment] {
        let ascending = SampleData.equipment.sorted(by: order.isInOrder)
        return isAscending ? ascending : ascending.reversed()
    }

    private func choose(_ new: Order) {
        isAscending = order == new ? !isAscending : true
        order = new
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
                Button("改日期", systemImage: "calendar") {}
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

private struct RowActions: View {
    @State private var items = SampleData.equipment
    @State private var reminders: Set<Equipment.ID> = []

    var body: some View {
        List(items) { item in
            EquipmentRow(item: item)
                .contextMenu {
                    reminderButton(item)
                    Button("分享", systemImage: "square.and.arrow.up") {}
                    Section { removeButton(item) }
                }
                .swipeActions(edge: .leading) { reminderButton(item) }
                .swipeActions { removeButton(item) }
        }
    }

    private func reminderButton(_ item: Equipment) -> some View {
        let isOn = reminders.contains(item.id)
        return Button(isOn ? "取消提醒" : "提醒我", systemImage: isOn ? "bell.slash" : "bell") {
            if isOn { reminders.remove(item.id) } else { reminders.insert(item.id) }
        }
    }

    private func removeButton(_ item: Equipment) -> some View {
        Button("移除", systemImage: "minus.circle", role: .destructive) { items.removeAll { $0.id == item.id } }
    }
}
