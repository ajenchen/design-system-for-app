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

/// The name of a page that people change right where it stands, above the first card.
struct WritingInTitle: View {
    @Environment(\.isOurs) private var isOurs
    @State private var name = "屋頂菜園換土"

    var body: some View {
        List {
            if isOurs {
                Ours.writtenName($name)
            } else {
                Section {} header: {
                    TextField("標題", text: $name, axis: .vertical)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .listRowInsets([.horizontal, .bottom], 0)
                }
            }
            Section { LabeledContent("集合地點", value: "東館屋頂") }
        }
    }
}

/// Swipe the first row to the left. Ours leaves the swipe as it is, and a long press on the row has the same actions.
struct SwipeAtLargestText: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        List {
            if isOurs {
                Text("三腳架").contextMenu { deleteButton }.swipeActions { deleteButton }
                Text("露營燈")
                    .contextMenu {
                        reminderButton
                        Section { deleteButton }
                    }
                    .swipeActions {
                        deleteButton
                        reminderButton
                    }
            } else {
                Text("三腳架").swipeActions { deleteButton }
                Text("露營燈").swipeActions {
                    deleteButton
                    reminderButton
                }
            }
        }
    }

    private var deleteButton: some View { Button("刪除", systemImage: "trash", role: .destructive) {} }
    private var reminderButton: some View { Button("提醒", systemImage: "bell") {} }
}

/// Which of several chosen rows hears that iOS has made its ground blue. A list does that in a column beside others.
struct ChosenRows: View {
    private struct Row: View {
        let name: String
        @Environment(\.backgroundProminence) private var prominence

        var body: some View { LabeledContent(name, value: prominence == .increased ? "底色深" : "底色淺") }
    }

    @State private var chosen: Set<Equipment.ID> = []

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.doubleColumn)) {
            List { Text("全部") }
        } content: {
            List(selection: $chosen) {
                ForEach(SampleData.equipment.prefix(4)) { Row(name: $0.name) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("器材")
        } detail: {
            Text("已選取\(chosen.count)件")
        }
    }
}
