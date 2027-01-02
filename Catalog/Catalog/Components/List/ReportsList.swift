import AppDesignSystem
import SwiftUI

/// What is broken in the community centre. A row says all that a row can say at once: unread, how far it is, how
/// important, until when and who looks after it. One report stays open beside the list while people choose several.
struct ReportsList: View {
    private enum Group: Hashable {
        case all, status(Report.Status)

        var name: String {
            switch self {
            case .all: "全部通報"
            case .status(let status): status.rawValue
            }
        }
    }

    private enum Order: String, CaseIterable, Identifiable {
        case reported = "通報時間"
        case due = "期限"
        case place = "地點"

        var id: Self { self }

        func isInOrder(_ first: Report, _ second: Report) -> Bool {
            switch self {
            // The numbers go up with the time.
            case .reported: first.id < second.id
            case .due: (first.due ?? .distantFuture) < (second.due ?? .distantFuture)
            case .place: first.place.localizedStandardCompare(second.place) == .orderedAscending
            }
        }
    }

    @State private var reports = Report.all
    @State private var group: Group? = .all
    @State private var open: Report.ID?
    @State private var order = Order.reported
    @State private var isAscending = true
    @State private var query = ""
    @State private var editMode = EditMode.inactive
    @State private var chosen: Set<Report.ID> = []
    /// How often iOS has emptied the selection by itself. Each time the list has to mark the open row again.
    @State private var emptied = 0
    @State private var undos = Undos()
    @State private var asksToDelete = false
    /// A phone opens with the reports. The groups are the page before.
    @State private var column = NavigationSplitViewColumn.content
    @State private var visibility = NavigationSplitViewVisibility.doubleColumn
    @Environment(\.horizontalSizeClass) private var width

    private var isEditing: Bool { editMode.isEditing }

    // TRIAL
    private let way = ProcessInfo.processInfo.environment["WAY"] ?? "7"
    @State private var log = ""
    @State private var keepsChosen = false
    private func note(_ words: String) { log += words + "; " }
    private func named(_ one: NavigationSplitViewColumn) -> String { one == .detail ? "detail" : one == .content ? "content" : "sidebar" }
    private var compactColumn: Binding<NavigationSplitViewColumn> {
        Binding { column } set: { new in
            let words = "iOS sets \(named(new)) \(width == .compact ? "compact" : "regular")\(isEditing ? " choosing" : "")"
            Task { @MainActor in note(words) }
            column = new
        }
    }

    var body: some View {
        if way == "pure" {
            PureSplit()
        } else {
            split.overlay(alignment: .bottom) {
                Text(log.isEmpty ? "-" : log).font(.system(size: 4)).allowsHitTesting(false).accessibilityIdentifier("trial-log")
            }
        }
    }

    private var split: some View {
        NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: compactColumn) {
            List(selection: $group) {
                NavigationLink(value: Group.all) { Label(Group.all.name, systemImage: "tray.full") }
                Section("狀態") {
                    ForEach(Report.Status.allCases) { status in
                        NavigationLink(value: Group.status(status)) { Text(status.rawValue) }
                    }
                }
            }
            .navigationTitle("通報")
        } content: {
            list
        } detail: {
            if let report = reports.first(where: { $0.id == open }) {
                ReportPage(report: report) {
                    withAnimation {
                        reports.removeAll { $0.id == report.id }
                        open = nil
                    }
                }
                .id(open)
            } else {
                NoSelection("未選取通報")
            }
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            // iOS 27.3 hides the list of an iPhone Duo that is held upright, and leaves it so when the phone was folded meanwhile.
            note(width == .compact ? "compact with \(named(column))" : "regular with \(named(column))")
            if width == .compact { visibility = .doubleColumn }
            if width == .regular, open == nil { open = shown.first?.id }
            if width == .regular, isEditing { column = open == nil ? .content : .detail }
            // 6: in the same update. 7 and 8: in the next one. 7 and 9 keep what is chosen when iOS empties it. 9 leaves the page.
            if width == .compact, isEditing {
                keepsChosen = way == "7" || way == "9"
                if way == "6" { column = .content }
                if way == "7" || way == "8" { Task { column = .content } }
            }
        }
        .onChange(of: column) { note("column \(named(column))") }
        // Whoever folds an iPhone Duo stays on the page that is open, or with the rows that they are choosing.
        .onChange(of: open) {
            if open == nil { if column == .detail { column = .content } } else if !isEditing || width == .regular { column = .detail }
        }
        .onChange(of: group) {
            visibility = .doubleColumn
            open = nil
            editMode = .inactive
        }
    }

    private var list: some View {
        let shown = shown
        return List(selection: rows) {
            ForEach(shown) { report in
                NavigationLink(value: report.id) { ReportRow(report: report) }
            }
        }
        .rows(.fromTop)
        .contentState(state(isEmpty: shown.isEmpty))
        .navigationTitle(isEditing && !chosen.isEmpty ? "已選取\(chosen.count)件" : (group ?? .all).name)
        // As in Contacts on iPad: wide-contacts-root.
        .navigationBarTitleDisplayMode(width == .regular && UIDevice.current.userInterfaceIdiom == .pad ? .inline : .automatic)
        .saysHowManyFound(shown.map(\.id), isSearching: !query.isEmpty)
        .searchable(text: $query, prompt: "搜尋通報")
        .toolbar(removing: isEditing ? .search : nil)
        // Nobody can change what they no longer see. While they choose, a row can go because of the field above the list on
        // iPad, of the page beside it and of the undo button.
        .onChange(of: shown.map(\.id)) { if isEditing { chosen.formIntersection(shown.map(\.id)) } }
        .onChange(of: editMode) {
            if !isEditing {
                chosen = []
                // The page that was open beside the list is not on the screen here, and a tap on its row would open nothing.
                if width == .compact, way != "8" { open = nil }
            }
        }
        .undoButton($undos) {
            EditListButton()
            if isEditing {
                ToolbarItem(placement: .bottomBar) {
                    Button("標示為已處理", systemImage: "checkmark.circle", action: finish).disabled(chosen.isEmpty)
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("刪除", systemImage: "trash", role: .destructive) { asksToDelete = true }
                        .disabled(chosen.isEmpty)
                        .confirmationDialog(
                            "要刪除\(chosen.count)件通報嗎？", isPresented: $asksToDelete, titleVisibility: .visible
                        ) {
                            Button("刪除", role: .destructive, action: delete)
                        } message: {
                            Text("寫下的經過會一起刪除。此動作無法還原。")
                        }
                }
            } else {
                MoreMenu {
                    ForEach(Order.allCases) { one in
                        Toggle(isOn: Binding { order == one } set: { _ in withAnimation { choose(one) } }) {
                            Text(one.rawValue)
                            if order == one { Text(isAscending ? "升冪排序" : "降冪排序") }
                        }
                    }
                }
                // In the middle column iOS puts the field above the list on iPhone too, and hides it when the app opens.
                // Settings has it at the bottom on iPhone and iPhone Duo, and above the list on iPad: signin-settings.
                if UIDevice.current.userInterfaceIdiom == .phone {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                }
            }
        }
        .environment(\.editMode, $editMode)
    }

    /// The open row, and in edit mode the chosen ones: List.spec.md.
    private var rows: Binding<Set<Report.ID>> {
        _ = emptied
        return Binding { isEditing ? chosen : Set([open].compactMap(\.self)) } set: { ids in
            note("rows \(ids.count)\(isEditing ? " choosing" : "")")
            if isEditing, ids.isEmpty, keepsChosen {
                keepsChosen = false
                emptied += 1
            } else if isEditing {
                chosen = ids
            } else if ids.isEmpty, width == .regular {
                emptied += 1
            } else {
                open = ids.first
                // What opened by itself beside the list nobody has asked for, so it stays unread.
                if let index = reports.firstIndex(where: { $0.id == open }) { reports[index].isUnread = false }
            }
        }
    }

    private var shown: [Report] {
        let words = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let found = reports.filter { report in
            let isInGroup = if case .status(let status) = group { report.status == status } else { true }
            return isInGroup && (words.isEmpty || report.name.localizedStandardContains(words))
        }
        let ascending = found.sorted(by: order.isInOrder)
        return isAscending ? ascending : ascending.reversed()
    }

    /// The same one again turns the order round: Menu.spec.md.
    private func choose(_ new: Order) {
        isAscending = order == new ? !isAscending : true
        order = new
    }

    private func state(isEmpty: Bool) -> ContentState {
        guard isEmpty else { return .ready }
        return query.isEmpty ? .empty("沒有通報", systemImage: "tray") : .noSearchResults(query)
    }

    private func delete() {
        withAnimation {
            if let open, chosen.contains(open) { self.open = nil }
            reports.removeAll { chosen.contains($0.id) }
            editMode = .inactive
        }
    }

    private func finish() {
        let finished = chosen
        undos.run("標示") { $reports.set(\.status, to: .done, of: finished) }
        withAnimation { editMode = .inactive }
    }
}

private struct ReportPage: View {
    let report: Report
    let delete: () -> Void

    @State private var asks = false

    var body: some View {
        List {
            ItemHeader(report.name, subtitle: report.place) { report.mark }
            Section { Text(report.words) }
            Section {
                LabeledContent("狀態", value: report.status.rawValue)
                LabeledContent("優先順序", value: report.importance?.rawValue ?? "未設定")
                LabeledContent("期限", value: report.due?.dayText(.numeric, today: SampleData.today) ?? "未設定")
                LabeledContent(
                    "負責人", value: report.people.isEmpty ? "未設定" : report.people.formatted(.list(type: .and))
                )
            }
            Section {
                Button(role: .destructive) { asks = true } label: {
                    // As wide as the row, so that the question stands above the row and not at the words.
                    Text("刪除通報").frame(maxWidth: .infinity, alignment: .leading)
                }
                .confirmationDialog("要刪除這筆通報嗎？", isPresented: $asks, titleVisibility: .visible) {
                    Button("刪除通報", role: .destructive, action: delete)
                } message: {
                    Text("此動作無法還原。")
                }
            }
        }
        .navigationTitle(report.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ReportRow: View {
    let report: Report

    var body: some View {
        ItemRow(report.name, people: faces, isUnread: report.isUnread) {
            report.mark
        } details: {
            ReportFacts(report: report)
        }
    }

    private var faces: [Avatar] {
        report.people.map { name in
            let label = name == report.people.first ? "負責人\(name)" : name
            return Avatar(.image(SampleData.face(name), name: name), size: .inline, label: label)
        }
    }
}

/// How far it is, how important and until when, below that the place. The first line is one text, which iOS breaks where
/// it has to. On the blue ground of an open row all of it is as white as the words.
private struct ReportFacts: View {
    let report: Report

    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        facts.dropFirst().reduce(facts[0].text) { Text("\($0) · \($1.text)") }
            .imageScale(.small)
            .accessibilityLabel(facts.map { $0.words }.joined(separator: "，"))
        Text(report.place)
    }

    private var facts: [(words: String, text: Text)] {
        var facts = [(words: report.status.rawValue, text: status)]
        if let importance = report.importance {
            let marks = Text(Image(systemName: importance.symbol))
            facts.append(("優先順序\(importance.rawValue)", isOnBlue ? marks : marks.foregroundStyle(.tint)))
        }
        if let due = report.due, report.status != .done {
            let day = due.dayText(.numeric, today: SampleData.today)
            let isLate = due < Calendar.current.startOfDay(for: SampleData.today)
            let text: Text = isLate && !isOnBlue ? Text(day).foregroundStyle(ColorToken.errorText.color) : Text(day)
            facts.append(("期限\(day)" + (isLate ? "，已逾期" : ""), text))
        }
        return facts
    }

    /// As the versions in App Store Connect: the symbol has the colour, the word does not.
    private var status: Text {
        let symbol = Text(Image(systemName: report.status.symbol))
        guard let color = report.status.color, !isOnBlue else { return Text("\(symbol) \(report.status.rawValue)") }
        return Text("\(symbol.foregroundStyle(color.color)) \(report.status.rawValue)")
    }

    private var isOnBlue: Bool { prominence == .increased }
}

private struct Report: Identifiable {
    /// Blue is somebody working on it, yellow is waiting, green is done. Grey is nobody's turn yet.
    enum Status: String, CaseIterable, Identifiable {
        case new = "還沒處理"
        case doing = "處理中"
        case waiting = "等零件"
        case done = "已處理"

        var id: Self { self }
        var symbol: String {
            switch self {
            case .new: "circle"
            case .doing: "circle.lefthalf.filled"
            case .waiting: "clock.fill"
            case .done: "checkmark.circle.fill"
            }
        }
        var color: ColorToken? {
            switch self {
            case .new: nil
            case .doing: .info
            case .waiting: .warning
            case .done: .success
            }
        }
    }

    /// As in Reminders: more marks for what is more important.
    enum Importance: String {
        case high = "高"
        case medium = "中"
        case low = "低"

        var symbol: String {
            switch self {
            case .high: "exclamationmark.3"
            case .medium: "exclamationmark.2"
            case .low: "exclamationmark"
            }
        }
    }

    let id: Int
    let name: String
    let kind: String
    let symbol: String
    let hue: Hue
    let place: String
    let words: String
    var status: Status
    var importance: Importance?
    var due: Date?
    /// Their names.
    var people: [String] = []
    var isUnread = false

    /// Many reports have the same one, so it is small.
    @MainActor var mark: Avatar { Avatar(.symbol(symbol, hue: hue), shape: .thing, size: .inline, label: kind) }

    private static func day(_ days: Int) -> Date? {
        Calendar.current.date(byAdding: .day, value: days, to: SampleData.today)
    }

    static let all: [Report] = [
        Report(
            id: 0, name: "冷氣在滴水", kind: "空調", symbol: "fan", hue: .turquoise, place: "圖書室",
            words: "水滴在小說那一排的書架上，先用水桶接著。", status: .doing, importance: .medium, due: day(1),
            people: ["許家禾"], isUnread: true
        ),
        Report(
            id: 1, name: "投影機開不了，換過燈泡也一樣，星期五的講座要用", kind: "器材", symbol: "videoprojector",
            hue: .purple, place: "活動中心", words: "按開關只亮橘燈，三秒後自己關掉。", status: .waiting,
            importance: .high, due: day(-1), people: ["葉沐恩", "唐語宸"], isUnread: true
        ),
        Report(
            id: 2, name: "大門關不緊", kind: "門窗", symbol: "door.left.hand.closed", hue: .amber, place: "木工坊",
            words: "要用力推才扣得上，晚上會被風吹開。", status: .new, importance: .low
        ),
        Report(
            id: 3, name: "水管漏水", kind: "水電", symbol: "drop", hue: .blue, place: "屋頂菜園",
            words: "南瓜那一區的接頭鬆了，地上都是水。", status: .doing, due: day(3), people: ["石承翰"]
        ),
        Report(
            id: 4, name: "樓梯的燈一直閃", kind: "水電", symbol: "lightbulb", hue: .yellow, place: "東館",
            words: "二樓轉角那一盞，晚上看不清楚台階。", status: .new, isUnread: true
        ),
        Report(
            id: 5, name: "還書箱卡住了", kind: "設備", symbol: "books.vertical", hue: .green, place: "西館",
            words: "一本大開本的書橫著卡在裡面，已經拿出來了。", status: .done, due: day(-3), people: ["方雅雲"]
        ),
    ]
}

/// TRIAL: iOS alone.
private struct PureSplit: View {
    @State private var open: Int? = 1
    @State private var column = NavigationSplitViewColumn.detail
    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            List(1..<5, selection: $open) { NavigationLink("第\($0)筆", value: $0) }
        } detail: {
            if let open { PurePage(number: open) } else { Text("未選取") }
        }
    }
}

private struct PurePage: View {
    let number: Int
    @State private var asks = false
    var body: some View {
        List {
            Text("開著的是\(number)")
            Button("刪除通報", role: .destructive) { asks = true }
                .confirmationDialog("要刪除這筆通報嗎？", isPresented: $asks, titleVisibility: .visible) {
                    Button("刪除", role: .destructive) {}
                }
            Text(asks ? "正在問" : "沒有在問")
        }
        .navigationTitle("通報")
    }
}
