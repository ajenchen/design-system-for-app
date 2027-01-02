import AppDesignSystem
import SwiftUI

/// The items of one project: search, filter, sort, and act on one or several of them.
struct WorkList: View {
    enum Page: Identifiable {
        case filter, create
        case assign(Set<WorkItem.ID>)
        case move(Set<WorkItem.ID>)
        case watch(Set<WorkItem.ID>)

        var id: String {
            switch self {
            case .filter: "filter"
            case .create: "create"
            case .assign: "assign"
            case .move: "move"
            case .watch: "watch"
            }
        }
    }

    let project: Project
    @Binding var selection: WorkItem.ID?
    @Binding var options: WorkOptions
    let isBesideItem: Bool

    @Environment(WorkStore.self) private var store
    @Environment(\.today) private var today
    @State private var filter = WorkFilter()
    @FocusState private var isTyping: Bool
    @State private var editMode = EditMode.inactive
    @State private var chosen: Set<WorkItem.ID> = []
    /// How often iOS has emptied the selection by itself. Each time the list has to mark the open item again.
    @State private var emptied = 0
    @State private var deleting: Set<WorkItem.ID> = []
    @State private var page: Page?

    private var isEditing: Bool { editMode.isEditing }
    /// Not before the items are there: a new one would stand alone, as if it were all there is.
    private var canCreate: Bool {
        store.canEdit && !project.isPrivate && (store.loading == .loaded || !store.items.isEmpty)
    }
    private var items: [WorkItem] { store.items.filter { $0.project == project } }
    private var shown: [WorkItem] {
        // A condition that is not filled in, or switched off, filters nothing.
        let isLooking = !filter.words.isEmpty || filter.count > 0
        return filter.apply(to: items, today: today).filter {
            options.shows($0, open: selection, withSubItems: isLooking, withClosed: filter.asksForClosed)
        }
    }

    var body: some View {
        ScrollViewReader { reader in
            list.onChange(of: store.shownAgain) { _, id in
                guard let id else { return }
                store.shownAgain = nil
                withAnimation { reader.scrollTo(id) }
            }
        }
    }

    @ViewBuilder private var list: some View {
        @Bindable var store = store
        let shown = shown
        List(selection: rows) { content(shown) }
        .rows(.fromTop)
        .environment(\.editMode, $editMode)
        .contextMenu(forSelectionType: WorkItem.ID.self) { ids in
            if store.canEdit { WorkMenu(ids: ids, page: $page, deleting: $deleting) }
        }
        .contentState(state(shown)) {
            if filter.count > 0 { Button("移除過濾條件") { withAnimation { filter.clearConditions() } } }
        } retry: {
            await store.refresh()
        }
        .refreshable { await store.refresh() }
        .navigationTitle(isEditing ? (chosen.isEmpty ? "選取工作" : "已選取\(chosen.count)件") : project.name)
        // Without a connection people still see what was saved, and how old it is, until there is one again.
        .navigationSubtitle(isKept ? "離線 · 1小時前更新" : "")
        // As in Contacts and Mail on iPad: wide-contacts-root. iOS would draw a large one there, and hide it when the app
        // opens. On an open iPhone Duo the one of Mail is large.
        // https://support.apple.com/zh-tw/guide/ipad/ipad99a3ef9e/ipados
        .navigationBarTitleDisplayMode(isBesideItem && UIDevice.current.userInterfaceIdiom == .pad ? .inline : .automatic)
        .onNetworkReturn(isOffline: isKept) { await store.refresh() }
        // As in Files: 全選 takes the place of the way back.
        .navigationBarBackButtonHidden(isEditing)
        .onChange(of: project) {
            // Modules and items are those of the project before, and so is what was chosen or can be taken back.
            filter = WorkFilter()
            selection = nil
            deleting = []
            edit(false)
            store[undosOn: nil] = Undos()
        }
        // Only what can be seen can be acted on. A chosen item can be finished or deleted beside the list meanwhile.
        .onChange(of: shown.map(\.id)) { _, ids in chosen.formIntersection(ids) }
        // Beside the list the app opens the first item by itself. Another project begins without one, and a search
        // leaves the one that is open, all as in Contacts: wide-contacts-root, -list-chosen, -search. Alone on the screen
        // the list comes first again, unless somebody has done something with that item.
        .onChange(of: isBesideItem && !store.items.isEmpty, initial: true) { _, hasBoth in
            if hasBoth, selection == nil {
                let first = options.groups(shown).first?.items.first?.id
                store.unasked = first
                selection = first
            } else if !hasBoth, selection == store.unasked {
                selection = nil
            }
        }
        .searchable(text: $filter.text, prompt: "搜尋標題或編號")
        .searchFocused($isTyping)
        // Next to the list the keyboard would cover the item that was just opened.
        .onChange(of: selection) { isTyping = false }
        .toolbar(removing: isEditing ? .search : nil)
        // After the search, or the title bar with it goes away while people search.
        .undoButton($store[undosOn: nil]) { if isEditing { editingBar } else { bar } }
        .sheet(item: $page) { sheet($0).specSurface() }
    }

    private var isKept: Bool { store.loading == .offline && !items.isEmpty }

    @ViewBuilder private func content(_ shown: [WorkItem]) -> some View {
        ForEach(options.groups(shown)) { group in
            Section {
                ForEach(group.items) { row($0) }
            } header: {
                if !group.id.isEmpty { Text(group.id) }
            }
        }
        if !items.isEmpty {
            Section {
                LoadMoreRow(hasMore: store.hasOlder(in: project)) { try await store.loadOlder() }
            } footer: {
                if !shown.isEmpty, !store.hasOlder(in: project) { Text("只列出最近五年更新過的工作。") }
            }
        }
    }

    /// Why there is nothing to see, if so.
    private func state(_ shown: [WorkItem]) -> ContentState {
        // Nothing found yet: what people look for can be among the older items, and the last row goes on loading them.
        guard shown.isEmpty, items.isEmpty || !store.hasOlder(in: project) else { return .ready }
        if project.isPrivate {
            return .noPermission("只有專案的成員看得到", description: "請專案的負責人\(project.lead.name)把你加進來。")
        }
        switch store.loading {
        case .loading:
            return .loading("正在載入工作")
        case .failed:
            return .failed("無法載入工作", description: "伺服器沒有回應，過一會兒再試。")
        case .offline where items.isEmpty:
            return .offline
        case .offline, .loaded:
            if items.isEmpty {
                return .empty(
                    "沒有工作", systemImage: "checklist", description: "寫下第一件要做的事。"
                )
            }
            if filter.count == 0 {
                guard filter.words.isEmpty else { return .noSearchResults(filter.words) }
                return .empty("工作都完成了", systemImage: "checkmark.circle", description: "「更多」裡可以顯示已完成的。")
            }
            return .empty("沒有符合的工作", systemImage: "line.3.horizontal.decrease", description: "少用幾個過濾條件試試。")
        }
    }

    /// Outside edit mode the list has one selected row, the item that is open. In edit mode it has the chosen ones.
    private var rows: Binding<Set<WorkItem.ID>> {
        _ = emptied
        return Binding {
            isEditing ? chosen : Set([selection].compactMap(\.self))
        } set: { ids in
            if isEditing {
                chosen = ids
            } else if ids.count > 1 {
                // With a keyboard or a trackpad people choose several rows without edit mode.
                chosen = ids
                editMode = .active
            } else if ids.isEmpty, isBesideItem {
                // When choosing is over. Nobody has closed the item that is open.
                emptied += 1
            } else {
                store.unasked = nil
                if let id = ids.first { store.read(id) }
                selection = ids.first
            }
        }
    }

    private func row(_ item: WorkItem) -> some View {
        NavigationLink(value: item.id) { WorkRow(item: item, grouping: options.grouping) }
            .swipeActions(edge: .leading) {
                if store.canEdit {
                    WorkActions.Read(ids: [item.id])
                    WorkActions.Finish(ids: [item.id])
                }
            }
            .swipeActions(edge: .trailing) {
                if store.canEdit {
                    // Red as the one of Reminders. Without the role, which would bring the red, because the row would go
                    // before the question: https://support.apple.com/zh-tw/guide/iphone/iph82596cb20/ios
                    WorkActions.Delete(ids: [item.id], deleting: $deleting, role: nil).tint(.red)
                    WorkActions.Take(ids: [item.id])
                }
            }
            .confirmsDeletion(of: $deleting, when: deleting == [item.id] && !isEditing)
    }

    // MARK: Bars

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            // As in Photos, where it stands beside 選取: photos-filtered-list.
            FilterButton(isOn: filter.count > 0) { page = .filter }
                .disabled(items.isEmpty)
        }
        MoreMenu { more.disabled(items.isEmpty) }
        // The search is at the bottom on iPhone and above the list on iPad, as in Contacts with its three columns. In
        // the middle one iOS puts it above the list on iPhone too, and hides it there when the app opens. An open
        // iPhone Duo counts as an iPhone: Settings has it at the bottom there too, signin-settings.
        // https://support.apple.com/zh-tw/guide/iphone/iph3e0ca2db/27/ios/27
        if UIDevice.current.userInterfaceIdiom == .phone {
            DefaultToolbarItem(kind: .search, placement: .bottomBar)
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        if canCreate {
            ToolbarItem(placement: .bottomBar) {
                Button("新增工作", systemImage: "plus") { page = .create }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut("n")
            }
        }
    }

    /// Choosing several comes first, then how the list looks, then the order, as in Files: files-menu.
    @ViewBuilder private var more: some View {
        if store.canEdit {
            Section {
                Button("選取", systemImage: "checkmark.circle") { edit(true) }
                    .disabled(shown.isEmpty)
            }
        }
        Section {
            Picker("分組方式", selection: $options.grouping.animation()) {
                ForEach(WorkOptions.Grouping.allCases) { Text($0.rawValue) }
            }
            .pickerStyle(.menu)
            Toggle("顯示已完成", isOn: Binding {
                options.showsClosed || filter.asksForClosed
            } set: { showsClosed in
                withAnimation { options.showsClosed = showsClosed }
            })
            .disabled(filter.asksForClosed)
        }
        Section {
            ForEach(WorkOptions.Order.allCases) { order in
                let isChosen = options.order == order
                Toggle(isOn: Binding { isChosen } set: { _ in withAnimation { options.choose(order) } }) {
                    Text(order.rawValue)
                    if isChosen { Text(options.isAscending ? "升冪排序" : "降冪排序") }
                }
            }
        }
    }

    @ToolbarContentBuilder private var editingBar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            let all = Set(shown.map(\.id))
            let hasAll = !all.isEmpty && chosen == all
            // Only words, as in Files: files-selected.
            Button(hasAll ? "取消全選" : "全選") { chosen = hasAll ? [] : all }
                .disabled(all.isEmpty)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("完成", systemImage: "checkmark", role: .confirm) { edit(false) }
                .keyboardShortcut(.cancelAction)
        }
        MoreMenu {
            WorkMenu(ids: chosen, page: $page, deleting: $deleting, isInBar: true) { edit(false) }
        }
        ToolbarItemGroup(placement: .bottomBar) {
            Group {
                Button("指派", systemImage: "person.badge.plus") { page = .assign(chosen) }
                WorkActions.Finish(ids: chosen) { edit(false) }
                WorkActions.Delete(ids: chosen, deleting: $deleting, role: nil)
                    .confirmsDeletion(of: $deleting, when: !deleting.isEmpty && isEditing) { edit(false) }
            }
            .disabled(chosen.isEmpty)
        }
    }

    private func edit(_ isOn: Bool) {
        withAnimation {
            chosen = []
            editMode = isOn ? .active : .inactive
        }
    }

    // MARK: Sheets

    @ViewBuilder private func sheet(_ page: Page) -> some View {
        switch page {
        case .filter:
            WorkFilterSheet(filter: $filter.animation(), items: items)
        case .create:
            WorkForm(project: project) { item in
                store.add(item)
                selection = item.id
            }
        case .assign(let ids):
            WorkPeopleSheet(store: store, field: .assignees, ids: ids) { edit(false) }
        case .move(let ids):
            WorkModuleSheet(ids: ids) { edit(false) }
        case .watch(let ids):
            WorkPeopleSheet(store: store, field: .watchers, ids: ids) { edit(false) }
        }
    }
}
