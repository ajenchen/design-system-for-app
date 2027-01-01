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
    @State private var selection: WorkItem.ID?
    /// What was just deleted on its own page. A phone shows that page until it has gone back to the list.
    @State private var leaving: WorkItem.ID?
    /// Here and not in the list, because the number beside a project counts what the list shows.
    @State private var options = WorkOptions()
    /// A phone opens with the items. The projects are the page before.
    @State private var column: NavigationSplitViewColumn
    /// The items and one of them, on every wide screen. The button in the corner brings the projects, as in Contacts.
    @State private var visibility = NavigationSplitViewVisibility.doubleColumn
    @Environment(\.horizontalSizeClass) private var width

    init(store: WorkStore = WorkStore(), project: Project = WorkData.projects[0], selection: WorkItem.ID? = nil) {
        _store = State(initialValue: store)
        _project = State(initialValue: project)
        _row = State(initialValue: project)
        _selection = State(initialValue: selection)
        _column = State(initialValue: selection == nil ? .content : .detail)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $column) {
            List(WorkData.projects, selection: $row) { project in
                NavigationLink(value: project) {
                    // On the link itself the number would stand behind the arrow.
                    Label(project.name, systemImage: project.symbol)
                        .badge(store.items.count {
                            $0.project == project && $0.isUnread && options.shows($0, open: selection)
                        })
                }
            }
            .navigationTitle("專案")
        } content: {
            WorkList(project: project, selection: $selection, options: $options, isBesideItem: width == .regular)
        } detail: {
            if let id = selection ?? (width == .compact ? leaving : nil) {
                NavigationStack { WorkDetail(id: id, isFirst: true) }.id(id)
            } else {
                NoSelection("未選取工作")
            }
        }
        .workStore(store)
        .onChange(of: row) { _, row in
            guard let row else { return }
            project = row
            visibility = .doubleColumn
        }
        .onChange(of: selection) { old, id in
            // Whoever folds an iPhone Duo or makes the window narrow stays where they are. Apple counts an item that
            // somebody selects: https://developer.apple.com/documentation/swiftui/navigationsplitview
            if id != nil, id != store.unasked {
                column = .detail
            } else if column == .detail {
                column = .content
            }
            // What was done on the page of an item goes with the page.
            if let old { store[undosOn: old] = [] }
        }
        .onChange(of: store.unasked) { _, id in
            if id == nil, selection != nil { column = .detail }
        }
        .onChange(of: store.items.map(\.id)) { _, ids in
            if let selection, !ids.contains(selection) { (leaving, self.selection) = (selection, nil) }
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
