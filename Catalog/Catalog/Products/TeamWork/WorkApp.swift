import AppDesignSystem
import SwiftUI

/// The work of a team: find it, follow it, get it done. The projects, the items of one, and one item stand beside each
/// other on a wide screen and one after the other on a phone.
struct WorkApp: View {
    @State private var store: WorkStore
    @State private var project: Project
    /// The row of the project. A phone that is back at the projects has none, and the list keeps its search and filter
    /// for whoever returns to the same project.
    @State private var row: Project?
    @State private var rows: RowSelection<WorkItem.ID>
    /// What was just deleted on its own page. A phone shows that page until it has gone back to the list.
    @State private var leaving: WorkItem.ID?
    /// Both here and not in the list, because the number beside a project counts what the list shows, and the first item that it
    /// shows is open beside it.
    @State private var options = WorkOptions()
    @State private var filter = WorkFilter()
    @Environment(\.horizontalSizeClass) private var width

    init(store: WorkStore = WorkStore(), project: Project = WorkData.projects[0], selection: WorkItem.ID? = nil) {
        _store = State(initialValue: store)
        _project = State(initialValue: project)
        _row = State(initialValue: project)
        _rows = State(initialValue: RowSelection(open: selection))
    }

    /// What the list shows, in its order.
    private var groups: [WorkOptions.Group] {
        // A condition that is not filled in, or switched off, filters nothing.
        let isLooking = !filter.words.isEmpty || filter.count > 0
        let items = store.items.filter { $0.project == project }
        return options.groups(filter.apply(to: items, today: store.today).filter {
            options.shows($0, open: rows.open, withSubItems: isLooking, withClosed: filter.asksForClosed)
        })
    }

    var body: some View {
        let groups = groups
        NavigationSplitView(columnVisibility: $rows.visibility, preferredCompactColumn: $rows.column) {
            List(WorkData.projects, selection: $row) { project in
                NavigationLink(value: project) {
                    // On the link itself the number would stand behind the arrow.
                    Label(project.name, systemImage: project.symbol)
                        .badge(store.items.count {
                            $0.project == project && $0.isUnread && options.shows($0, open: rows.open)
                        })
                }
            }
            .navigationTitle("專案")
        } content: {
            WorkList(
                project: project, groups: groups, rows: $rows, options: $options, filter: $filter,
                isBesideItem: width == .regular
            )
        } detail: {
            if let id = rows.open ?? (width == .compact ? leaving : nil) {
                NavigationStack { WorkDetail(id: id, isFirst: true) }.id(id)
            } else {
                NoSelection("未選取工作")
            }
        }
        // Not `row`, which a phone empties on the way back to the projects.
        .keepsRows($rows, of: groups.flatMap { $0.items.map(\.id) }, in: project)
        .workStore(store)
        .onChange(of: row) { _, row in
            guard let row else { return }
            // Modules are those of the project before.
            if row != project { filter = WorkFilter() }
            project = row
            // Also when it is the project from before.
            rows.visibility = .doubleColumn
        }
        // Whoever opens or folds an iPhone Duo is no longer on the way back from it.
        .onChange(of: width) { leaving = nil }
        .onChange(of: store.items.map(\.id)) { _, ids in
            guard let open = rows.open, !ids.contains(open) else { return }
            // Beside the list nobody has to go back. Folded after that, the phone has the list and no page of what is gone.
            if width == .compact { leaving = open }
            rows.open = nil
        }
    }
}

/// The company has decided to go on without the app. What people did is not lost.
struct WorkClosed: View {
    var body: some View {
        List {}
            .contentState(
                .empty("手機版已停止服務", systemImage: "iphone.slash", description: "工作都還在，請用電腦打開網頁版。")
            ) {
                ShareLink("把網址傳到電腦", item: URL(string: "https://example.com/work")!)
            }
    }
}
