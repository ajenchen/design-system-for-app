import AppDesignSystem
import SwiftUI

/// The smaller pieces of an item. Each one is an item of its own.
struct WorkSubItems: View {
    let item: WorkItem
    @Binding var adds: Bool

    @Environment(WorkStore.self) private var store

    var body: some View {
        Section(isLarge ? "底下的工作" : "子任務") {
            ForEach(store.children(of: item.id)) { child in
                NavigationLink {
                    WorkDetail(id: child.id).onAppear { store.read(child.id) }
                } label: {
                    WorkRow(item: child)
                }
                .swipeActions(edge: .leading) {
                    if store.canEdit {
                        WorkActions.Read(ids: [child.id])
                        WorkActions.Finish(ids: [child.id], page: item.id)
                    }
                }
            }
            if store.canEdit {
                Button(isLarge ? "新增工作" : "新增子任務", systemImage: "plus") { adds = true }
                    .labelStyle(.besideUnread)
            }
        }
        .rows(.fromTop)
    }

    private var isLarge: Bool { item.kind.level == .large }
}
