import AppDesignSystem
import SwiftUI

/// What people can do with one or several items. The same buttons are in the swipe actions, in the menu of a row and in
/// the bar of the edit mode, so that an action has one name and one symbol everywhere.
enum WorkActions {
    struct Finish: View {
        let ids: Set<WorkItem.ID>
        /// The item on whose page this is, or `nil` in the list.
        var page: WorkItem.ID?
        var done: () -> Void = {}
        @Environment(WorkStore.self) private var store

        var body: some View {
            let isOver = !ids.isEmpty && store.all(ids) { $0.status.isClosed }
            Button(isOver ? "改回進行中" : "標示為已完成", systemImage: isOver ? "arrow.uturn.backward" : "checkmark") {
                store.act(on: "狀態", of: ids, page: page) {
                    store.edit($0, .status, to: isOver ? .doing : .done)
                }
                done()
            }
        }
    }

    struct Take: View {
        let ids: Set<WorkItem.ID>
        var done: () -> Void = {}
        @Environment(WorkStore.self) private var store

        var body: some View {
            let isMine = !ids.isEmpty && store.all(ids) { $0.assignees.contains(WorkData.me) }
            Button(isMine ? "不再負責" : "指派給我", systemImage: isMine ? "person.badge.minus" : "person.badge.plus") {
                store.act(on: "指派", of: ids) { id in
                    // Whose it is already, with several items, stays where they are among the others.
                    guard let people = store.item(id)?.assignees, people.contains(WorkData.me) == isMine else { return }
                    store.edit(id, .assignees, to: isMine ? people.filter { $0 != WorkData.me } : people + [WorkData.me])
                }
                done()
            }
        }
    }

    struct Read: View {
        let ids: Set<WorkItem.ID>
        var done: () -> Void = {}
        @Environment(WorkStore.self) private var store

        var body: some View {
            let isRead = store.all(ids) { !$0.isUnread }
            Button(
                isRead ? "標示為未讀" : "標示為已讀", systemImage: isRead ? "envelope.badge" : "envelope.open"
            ) {
                for id in ids { store.update(id) { $0.isUnread = isRead } }
                done()
            }
        }
    }

    /// Asks first: put `confirmsDeletion(of:when:)` where the question belongs.
    struct Delete: View {
        let ids: Set<WorkItem.ID>
        @Binding var deleting: Set<WorkItem.ID>
        /// None in a swipe: with this role iOS takes the row away, and the question does not appear. None in a bar
        /// either, where Files shows the trash like the other actions.
        var role: ButtonRole? = .destructive

        var body: some View {
            Button("刪除", systemImage: "trash", role: role) { deleting = ids }
        }
    }
}

/// The menu of a row, and 「更多」 in the bar of the edit mode. What can be done with a swipe comes first.
struct WorkMenu: View {
    let ids: Set<WorkItem.ID>
    @Binding var page: WorkList.Page?
    @Binding var deleting: Set<WorkItem.ID>
    /// The bar itself has 指派, 標示為已完成 and 刪除.
    var isInBar = false
    var done: () -> Void = {}
    @Environment(WorkStore.self) private var store

    var body: some View {
        if !ids.isEmpty {
            Section {
                WorkActions.Read(ids: ids, done: done)
                if !isInBar { WorkActions.Finish(ids: ids, done: done) }
                WorkActions.Take(ids: ids, done: done)
                if !isInBar { Button("指派給其他人⋯", systemImage: "person.badge.plus") { page = .assign(ids) } }
            }
            Section {
                priority
                Button("改模組⋯", systemImage: "folder") { page = .move(ids) }
                Button("追蹤的人⋯", systemImage: "bell") { page = .watch(ids) }
            }
            if !isInBar {
                Section {
                    WorkActions.Delete(ids: ids, deleting: $deleting)
                }
            }
        }
    }

    /// A menu in the menu. Nothing is marked while the items differ.
    private var priority: some View {
        let shared = Set(store.items.filter { ids.contains($0.id) }.map(\.priority))
        return Picker("優先順序", systemImage: "exclamationmark", selection: Binding {
            shared.count == 1 ? shared.first : nil
        } set: { priority in
            guard let priority else { return }
            store.act(on: "優先順序", of: ids) { store.edit($0, .priority, to: priority) }
            done()
        }) {
            ForEach(WorkItem.Priority.allCases) {
                $0.choice.tag(Optional($0))
            }
        }
        .pickerStyle(.menu)
    }
}

extension WorkStore {
    func all(_ ids: Set<WorkItem.ID>, _ test: (WorkItem) -> Bool) -> Bool {
        items.allSatisfy { !ids.contains($0.id) || test($0) }
    }
}

extension View {
    /// Asks before items are deleted, and the question points at this view. After a tap in 「更多」 nothing is left to
    /// point at, so there it stands in the middle: Alert.spec.md.
    func confirmsDeletion(
        of ids: Binding<Set<WorkItem.ID>>, when isHere: Bool, isFromMore: Bool = false, done: @escaping () -> Void = {}
    ) -> some View {
        modifier(ConfirmDeletion(ids: ids, isHere: isHere, isFromMore: isFromMore, done: done))
    }
}

private struct ConfirmDeletion: ViewModifier {
    @Binding var ids: Set<WorkItem.ID>
    let isHere: Bool
    let isFromMore: Bool
    let done: () -> Void
    @Environment(WorkStore.self) private var store

    func body(content: Content) -> some View {
        let asks = Binding { isHere } set: { if !$0 { ids = [] } }
        if isFromMore {
            content.alert(question, isPresented: asks) {
                Button("取消", role: .cancel) {}
                delete
            } message: {
                consequence
            }
        } else {
            content.confirmationDialog(question, isPresented: asks, titleVisibility: .visible) {
                delete
            } message: {
                consequence
            }
        }
    }

    private var delete: some View {
        Button("刪除", role: .destructive) {
            withAnimation { store.delete(ids) }
            done()
        }
    }

    /// Only normal items have sub-items, and only large ones have work below them that stays.
    private var consequence: Text {
        let levels = Set(store.items.filter { ids.contains($0.id) }.map(\.kind.level))
        return switch (levels.contains(.normal), levels.contains(.large)) {
        case (true, false): Text("子任務、留言和照片會一起刪除。此動作無法還原。")
        case (true, true): Text("子任務、留言和照片會一起刪除，專題底下的工作會留著。此動作無法還原。")
        case (false, true): Text("留言和照片會一起刪除，底下的工作會留著。此動作無法還原。")
        case (false, false): Text("留言和照片會一起刪除。此動作無法還原。")
        }
    }

    private var question: String {
        let first = store.items.first { ids.contains($0.id) }
        return ids.count == 1 ? "要刪除「\(first?.title ?? "")」嗎？" : "要刪除這\(ids.count)件工作嗎？"
    }
}

/// The people of several items: who is chosen belongs to all of them. Whoever belongs to only some of them says so in
/// the second line, and stays as before until somebody chooses that person.
struct WorkPeopleSheet: View {
    let store: WorkStore
    let field: WorkField<[Person]>
    let ids: Set<WorkItem.ID>
    let done: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var people: [PersonItem]
    private let before: [PersonItem]
    private let everybody: [PersonItem]
    private var hasChanges: Bool { people != before }

    init(store: WorkStore, field: WorkField<[Person]>, ids: Set<WorkItem.ID>, done: @escaping () -> Void) {
        self.store = store
        self.field = field
        self.ids = ids
        self.done = done
        let teams = store.items.filter { ids.contains($0.id) }.map { Set($0[keyPath: field.path]) }
        before = WorkData.people.filter { person in teams.allSatisfy { $0.contains(person) } }.map(\.item)
        everybody = WorkData.people.map { person in
            let count = teams.count { $0.contains(person) }
            guard count > 0, count < teams.count else { return person.item }
            return PersonItem(
                id: person.id, name: person.name, subtitle: "\(teams.count)件裡的\(count)件", image: person.face
            )
        }
        _people = State(initialValue: before)
    }

    var body: some View {
        NavigationStack {
            PeoplePicker(everybody, selection: $people, suggestions: everybody.filter { $0.id == WorkData.me.item.id })
            .navigationTitle(ids.count == 1 ? field.name : "\(ids.count)件的\(field.name)")
            .sheetCancelButton(hasChanges: hasChanges)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存", systemImage: "checkmark", role: .confirm, action: save)
                }
            }
        }
    }

    private func save() {
        if hasChanges {
            store.act(on: field.name, of: ids) { id in
                guard let team = store.item(id)?[keyPath: field.path] else { return }
                let removed = Set(before.map(\.id)).subtracting(people.map(\.id))
                let kept = team.filter { !removed.contains($0.id) }
                let new = people.map { WorkData.person($0.id) }.filter { !kept.contains($0) }
                store.edit(id, field, to: kept + new)
            }
            done()
        }
        dismiss()
    }
}

/// One module from many. A tap chooses it and closes the sheet; the list then offers to take it back.
struct WorkModuleSheet: View {
    let ids: Set<WorkItem.ID>
    var done: () -> Void = {}
    @Environment(WorkStore.self) private var store

    var body: some View {
        let items = store.items.filter { ids.contains($0.id) }
        let modules = Set(items.map(\.module))
        NavigationStack {
            if let project = items.first?.project {
                // Nothing is marked when they are in different modules.
                WorkModuleList(project: project, module: modules.count == 1 ? modules.first ?? nil : nil) { module in
                    guard let module else { return }
                    store.act(on: "模組", of: ids) { store.edit($0, .module, to: module) }
                    done()
                }
                .sheetCancelButton()
            }
        }
    }
}
