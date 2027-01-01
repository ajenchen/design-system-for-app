import AppDesignSystem
import SwiftUI

enum ListExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "grouped": GroupedList()
        case "plain": PlainList()
        case "edit": EditList()
        case "sidebar": SidebarList()
        case "middle": MiddleList()
        case "reports": ReportsList()
        case "heights": ListHeights()
        default: MissingExample(id: id)
        }
    }
}

private struct GroupedList: View {
    private let available = SampleData.equipment.filter { $0.status == .available }
    private let others = SampleData.equipment.filter { $0.status != .available }
    /// What this person waits for.
    @State private var queued: Set<Equipment.ID> = []

    var body: some View {
        List {
            Section {
                ForEach(available.prefix(3)) { item in
                    NavigationLink(value: item) {
                        ItemRow(item.name, subtitle: item.place.name) {
                            Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                        }
                    }
                }
            } header: {
                Text("可以借")
            } footer: {
                Text("借用前請先看每件器材的最長天數。")
            }
            Section {
                ForEach(others) { item in
                    NavigationLink(value: item) { EquipmentRow(item: item) }
                        .swipeActions {
                            if item.status == .onLoan { QueueButton(isQueued: isQueued(for: item)) }
                        }
                }
            } header: {
                Text("暫時不能借")
            } footer: {
                if !queued.isEmpty {
                    let names = others.filter { queued.contains($0.id) }.map(\.name)
                    Text("正在候補\(names.formatted(.list(type: .and)))，輪到你就通知你。")
                }
            }
        }
        .navigationDestination(for: Equipment.self) { item in
            EquipmentDetail(item: item, isQueued: isQueued(for: item)) { _, _ in }
        }
    }

    private func isQueued(for item: Equipment) -> Binding<Bool> {
        Binding { queued.contains(item.id) } set: { if $0 { queued.insert(item.id) } else { queued.remove(item.id) } }
    }
}

private struct Loan: Identifiable {
    let id: Int
    let name: String
    let day: String
}

private let loans: [(month: String, loans: [Loan])] = [
    ("3月", [
        Loan(id: 0, name: "投影機", day: SampleData.day(-1)),
        Loan(id: 1, name: "園藝工具組", day: SampleData.day(-6)),
    ]),
    ("2月", [
        Loan(id: 2, name: "天文望遠鏡", day: SampleData.day(-10)),
        Loan(id: 3, name: "三腳架", day: SampleData.day(-10)),
        Loan(id: 4, name: "無線麥克風", day: SampleData.day(-22)),
        Loan(id: 5, name: "露營燈", day: SampleData.day(-27)),
    ]),
    ("1月", [
        Loan(id: 6, name: "充電電鑽", day: SampleData.day(-45)),
        Loan(id: 7, name: "補光燈", day: SampleData.day(-50)),
        Loan(id: 8, name: "三腳架", day: SampleData.day(-62)),
    ]),
]

private struct PlainList: View {
    var body: some View {
        List(loans, id: \.month) { group in
            Section(group.month) {
                ForEach(group.loans) { ItemRow($0.name, value: $0.day) }
            }
        }
        // As the people in Contacts: `contacts-list`.
        .listStyle(.plain)
        .refreshable {}
    }
}

private struct EditList: View {
    @State private var items = Array(SampleData.equipment.prefix(6))
    @State private var selection: Set<Equipment.ID> = ["lantern", "microphone"]
    @State private var editMode = EditMode.active
    @State private var undos: [Undo] = []

    var body: some View {
        NavigationStack {
            List(selection: $selection) {
                ForEach(items) { item in
                    ItemRow(item.name, subtitle: item.place.name) {
                        Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                    }
                    .accessibilityIdentifier(item.id)
                }
                .onMove { items.move(fromOffsets: $0, toOffset: $1) }
            }
            .contentState(
                items.isEmpty
                    ? .empty("沒有喜好項目", systemImage: "star", description: "加入常借的器材，下次從這裡直接借。") : .ready
            )
            .navigationTitle(editMode.isEditing && !selection.isEmpty ? "已選取\(selection.count)件" : "喜好項目")
            .onChange(of: editMode) { if !editMode.isEditing { selection = [] } }
            .undoButton($undos) {
                ToolbarItem(placement: .topBarLeading) {
                    if editMode.isEditing {
                        let hasAll = !items.isEmpty && selection.count == items.count
                        // Only words, as in Files: files-selected.
                        Button(hasAll ? "取消全選" : "全選") { selection = hasAll ? [] : Set(items.map(\.id)) }
                            .disabled(items.isEmpty)
                    }
                }
                EditListButton()
                if editMode.isEditing {
                    ToolbarItem(placement: .bottomBar) {
                        Button("借用", systemImage: "calendar.badge.plus") {}.disabled(selection.isEmpty)
                    }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button("從喜好項目中移除", systemImage: "star.slash", action: remove)
                            .disabled(selection.isEmpty)
                    }
                }
            }
            .environment(\.editMode, $editMode)
        }
    }

    private func remove() {
        let before = items
        withAnimation { items.removeAll { selection.contains($0.id) } }
        selection = []
        undos.append(Undo("移除") { withAnimation { items = before } })
    }
}

/// Rows with two, three and five lines, that open a page and that people can choose and move.
private struct ListHeights: View {
    private struct Course: Identifiable {
        let name: String
        let room: String
        let symbol: String
        let hue: Hue
        var text: String?
        var id: String { name }
    }

    @State private var chosen: Set<Course.ID> = []
    @State private var courses = [
        Course(name: "木工入門", room: "木工坊", symbol: "hammer", hue: .amber),
        Course(
            name: "認識春天的星座", room: "活動中心", symbol: "moon.stars", hue: .indigo,
            text: "雲太多就改到星期一晚上，望遠鏡和腳架都由我們準備，穿暖一點就好。"
        ),
        Course(name: "屋頂菜園換土", room: "東館屋頂", symbol: "leaf", hue: .green, text: "帶手套和帽子"),
        Course(
            name: "用回收木料做一張可以收起來的小茶几", room: "木工坊", symbol: "table.furniture", hue: .purple,
            text: "材料費在現場收，記得穿包住腳趾的鞋子。做到一半的作品可以先放在木工坊，下個星期再來完成。"
        ),
    ]

    var body: some View {
        List(selection: $chosen) {
            ForEach(courses) { course in
                NavigationLink(value: course.id) {
                    ItemRow(course.name, subtitle: course.room) {
                        Avatar(.symbol(course.symbol, hue: course.hue), shape: .thing)
                    } details: {
                        if let text = course.text { Text(text) }
                    }
                }
            }
            .onMove { courses.move(fromOffsets: $0, toOffset: $1) }
        }
        .rows(.fromTop)
        .navigationDestination(for: Course.ID.self) { Text($0) }
        .toolbar { EditListButton() }
    }
}

private struct SidebarList: View {
    private enum Group: Hashable {
        case all, mine, saved, place(Place.ID)
    }

    @State private var group: Group?
    @State private var showsPlaces = true
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            List(selection: $group) {
                NavigationLink(value: Group.all) { Label("全部器材", systemImage: "shippingbox") }
                NavigationLink(value: Group.mine) {
                    LabeledContent {
                        Text(items(in: .mine).count, format: .number)
                    } label: {
                        Label("我借的", systemImage: "clock")
                    }
                }
                NavigationLink(value: Group.saved) { Label("喜好項目", systemImage: "star") }
                Section("取件地點", isExpanded: $showsPlaces) {
                    ForEach(SampleData.places) { place in
                        NavigationLink(value: Group.place(place.id)) {
                            Label(place.name, systemImage: "mappin.and.ellipse")
                        }
                    }
                }
            }
            .navigationTitle("器材借用")
        } detail: {
            NavigationStack {
                let items = items(in: group ?? .all)
                List(items) { item in
                    NavigationLink(value: item) { EquipmentRow(item: item) }
                }
                .contentState(items.isEmpty ? .empty("這裡沒有器材", systemImage: "shippingbox") : .ready)
                .navigationTitle(title)
                .navigationDestination(for: Equipment.self) { EquipmentDetail(item: $0) { _, _ in } }
            }
            // Another group begins with its own list, also when something of the one before is open.
            .id(group)
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            if width == .regular, group == nil { group = .all }
        }
    }

    private var title: String {
        switch group ?? .all {
        case .all: "全部器材"
        case .mine: "我借的"
        case .saved: "喜好項目"
        case .place(let id): SampleData.places.first { $0.id == id }?.name ?? ""
        }
    }

    private func items(in group: Group) -> [Equipment] {
        switch group {
        case .all: SampleData.equipment
        case .mine: SampleData.equipment.filter { $0.status == .onLoan }
        case .saved: Array(SampleData.equipment.prefix(3))
        case .place(let id): SampleData.equipment.filter { $0.place.id == id }
        }
    }
}

/// Three columns: the groups, what is in one of them, and one thing. Mail has its messages in the middle as well.
private struct MiddleList: View {
    private enum Group: Hashable {
        case all, status(LoanStatus)

        var name: String {
            switch self {
            case .all: "全部器材"
            case .status(let status): status.rawValue
            }
        }
    }

    @State private var group: Group? = .all
    @State private var open: Equipment.ID?
    @State private var column = NavigationSplitViewColumn.content
    @State private var visibility = NavigationSplitViewVisibility.doubleColumn
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $column) {
            List(selection: $group) {
                NavigationLink(value: Group.all) { Label(Group.all.name, systemImage: "shippingbox") }
                Section("狀態") {
                    ForEach(LoanStatus.allCases) { status in
                        NavigationLink(value: Group.status(status)) { Text(status.rawValue) }
                    }
                }
            }
            .navigationTitle("器材借用")
        } content: {
            List(items, selection: $open) { item in
                NavigationLink(value: item.id) { EquipmentRow(item: item) }
            }
            .navigationTitle((group ?? .all).name)
            // As in Contacts on iPad: wide-contacts-root.
            .navigationBarTitleDisplayMode(width == .regular && UIDevice.current.userInterfaceIdiom == .pad ? .inline : .automatic)
        } detail: {
            if let item = items.first(where: { $0.id == open }) {
                EquipmentDetail(item: item) { _, _ in }
            } else {
                NoSelection("未選取器材")
            }
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            if width == .regular, open == nil { open = items.first?.id }
        }
        .onChange(of: group) { visibility = .doubleColumn }
    }

    private var items: [Equipment] {
        guard case .status(let status) = group else { return SampleData.equipment }
        return SampleData.equipment.filter { $0.status == status }
    }
}
