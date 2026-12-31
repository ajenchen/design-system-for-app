import SwiftUI

struct FilledButtonInList: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        List {
            Section("清單裡") {
                if isOurs { button.labelStyle(.titleAndIcon) } else { button }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack {
                Text("清單外面")
                button
            }
            .padding()
        }
    }

    private var button: some View {
        Button("借用", systemImage: "calendar.badge.plus") {}.buttonStyle(.borderedProminent)
    }
}

/// The usual way to say that a button is at work: the wheel of iOS beside the words.
struct SpinnerInFilledButton: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        VStack {
            working.buttonStyle(.borderedProminent)
            working.buttonStyle(.bordered)
        }
    }

    @ViewBuilder private var working: some View {
        if isOurs {
            Ours.workingButton("傳送中")
        } else {
            Button {} label: {
                HStack {
                    ProgressView()
                    Text("傳送中")
                }
            }
        }
    }
}

/// Two buttons below each other in one row, which is how a row gets more than one.
struct ButtonsInOneRow: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        List {
            VStack(alignment: .leading) {
                if isOurs { buttons.labelStyle(.titleAndIcon) } else { buttons }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Group {
            Button("更新時間", systemImage: "arrow.clockwise") {}
            Button {} label: {
                Label { Text("更新中⋯") } icon: { ProgressView() }
            }
        }
        .buttonStyle(.bordered)
    }
}

/// Swipe a row to the left and tap 刪除: a question should come.
struct SwipeThatAsks: View {
    /// Whether the question belongs to the row or to the whole list.
    let asksOnRow: Bool

    @Environment(\.isOurs) private var isOurs
    @State private var asked: Equipment.ID?

    var body: some View {
        if asksOnRow {
            list
        } else {
            list.confirmationDialog("刪除？", isPresented: isAsked(nil)) { sure }
        }
    }

    private var list: some View {
        List {
            Section {
                ForEach(SampleData.equipment.prefix(4)) { row($0) }
            } footer: {
                Text("往左滑，按「刪除」，應該會先問。")
            }
        }
    }

    @ViewBuilder private func row(_ item: Equipment) -> some View {
        // As wide as the row, so that the question stands at the row and not at the words.
        let name = Text(item.name).frame(maxWidth: .infinity, alignment: .leading).swipeActions {
            if isOurs {
                Button("刪除", systemImage: "trash") { asked = item.id }.tint(.red)
            } else {
                Button("刪除", systemImage: "trash", role: .destructive) { asked = item.id }
            }
        }
        if asksOnRow {
            name.confirmationDialog(
                "刪除？", isPresented: isAsked(item.id), titleVisibility: isOurs ? .visible : .automatic
            ) { sure }
        } else {
            name
        }
    }

    private var sure: some View {
        Button("確定刪除", role: .destructive) {}
    }

    private func isAsked(_ id: Equipment.ID?) -> Binding<Bool> {
        Binding { asked != nil && (id == nil || asked == id) } set: { if !$0 { asked = nil } }
    }
}

/// A table in which several rows are chosen, and which can be sorted.
struct SortedTable: View {
    @Environment(\.isOurs) private var isOurs
    @State private var chosen: Set<Equipment.ID> = ["tripod", "microphone"]
    @State private var order = [KeyPathComparator(\Equipment.name)]

    var body: some View {
        Group {
            if isOurs {
                Table(SampleData.equipment, selection: $chosen) {
                    TableColumn("器材", value: \.name)
                    TableColumn("取件地點", value: \.place.name)
                    TableColumn("狀態", value: \.status.rawValue)
                }
            } else {
                Table(SampleData.equipment.sorted(using: order), selection: $chosen, sortOrder: $order) {
                    TableColumn("器材", value: \.name)
                    TableColumn("取件地點", value: \.place.name)
                    TableColumn("狀態", value: \.status.rawValue)
                }
            }
        }
        .environment(\.editMode, .constant(.active))
    }
}

struct SwipeAtLargestText: View {
    var body: some View {
        List {
            Text("三腳架").swipeActions { Button("刪除", systemImage: "trash", role: .destructive) {} }
            Text("露營燈").swipeActions {
                Button("刪除", systemImage: "trash", role: .destructive) {}
                Button("提醒", systemImage: "bell") {}
            }
        }
    }
}
