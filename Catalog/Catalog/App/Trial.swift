import AppDesignSystem
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Trial: the list of the sample product beside a page, built with more and more of what the product has, to see from
/// which part on the ground of the open row stays behind when an iPad is turned.
struct TrialSplit: View {
    /// `low`: an open row near the lower edge. `set`: the selection is a set. `search`, `state`, `ours`: see below.
    let parts: Set<String>

    @State private var store = WorkStore()
    @State private var project: Project? = WorkData.projects[0]
    @State private var one: WorkItem.ID?
    @State private var several: Set<WorkItem.ID>
    @State private var words = ""
    @State private var visibility = NavigationSplitViewVisibility.doubleColumn

    init(_ parts: Set<String>) {
        self.parts = parts
        let id = parts.contains("low") ? "MEM-121" : "MEM-128"
        _one = State(initialValue: id)
        _several = State(initialValue: [id])
    }

    private var items: [WorkItem] {
        store.items.filter { $0.project == WorkData.projects[0] && ($0.kind != .sub) && (!$0.status.isClosed || $0.id == one) }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            List(WorkData.projects, selection: $project) { project in
                NavigationLink(value: project) { Label(project.name, systemImage: project.symbol) }
            }
            .navigationTitle("專案")
        } content: {
            page
                .navigationTitle("試驗")
                .navigationBarTitleDisplayMode(.inline)
        } detail: {
            if parts.contains("detail"), let id = parts.contains("set") ? several.first : one {
                NavigationStack { WorkDetail(id: id, isFirst: true) }
            } else {
                Text("未選取工作")
            }
        }
        .workStore(store)
    }

    @ViewBuilder private var page: some View {
        if parts.contains("search") {
            list.searchable(text: $words, prompt: "搜尋標題或編號")
        } else {
            list
        }
    }

    @ViewBuilder private var list: some View {
        if parts.contains("state") {
            rows
                .contextMenu(forSelectionType: WorkItem.ID.self) { _ in Button("標示為已讀") {} }
                .contentState(.ready)
                .refreshable {}
        } else {
            rows
        }
    }

    /// Without `.rows(…)` nothing of ours stands from the top, and nothing of ours touches the cells.
    private var rows: some View { choice.rows(parts.contains("ours") ? .fromTop : .centered) }

    @ViewBuilder private var choice: some View {
        if parts.contains("set") {
            List(selection: $several) { content }
        } else {
            List(selection: $one) { content }
        }
    }

    private var content: some View {
        ForEach(items) { item in
            NavigationLink(value: item.id) {
                if parts.contains("ours") {
                    WorkRow(item: item)
                } else {
                    VStack(alignment: .leading) {
                        Text(item.title + "，每一列都寫長一點").font(.headline)
                        Text(item.status.rawValue).font(.subheadline)
                        Text(item.id).font(.subheadline)
                    }
                    // As our rows have it: what stands before the words does not count for the line.
                    .padding(.leading, 40)
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 40 }
                }
            }
        }
    }
}

/// Trial: rows from the top that are open, chosen, moved and deleted, one after the other.
struct TrialEdit: View {
    @State private var items = WorkStore().items.filter { $0.project == WorkData.projects[0] && $0.kind != .sub }
    @State private var chosen: Set<WorkItem.ID> = ["MEM-128"]

    var body: some View {
        NavigationSplitView {
            List(selection: $chosen) {
                ForEach(items) { WorkRow(item: $0) }
                    .onMove { items.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { items.remove(atOffsets: $0) }
            }
            .rows(.fromTop)
            .navigationTitle("試驗")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { EditButton() }
        } detail: {
            Text("未選取工作")
        }
        .workStore(WorkStore())
    }
}

/// Trial: rows from the top with everything that can stand beside or in them, in the lists of iOS, to see what iOS says
/// about each of them.
struct TrialMarks: View {
    /// `plain`, `inset` or `sidebar`.
    let style: String

    @State private var chosen: Set<String> = []
    @State private var names = ["link", "long", "tag", "button"]
    @State private var isOpen = true
    private let note = "把投影機、兩條延長線和三顆電池放回活動中心的櫃子裡，再拍一張照片"

    var body: some View {
        NavigationStack {
            styled
                .rows(.fromTop)
                .navigationTitle("試驗")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem { Menu("更多", systemImage: "ellipsis") { Button("反過來排") { names.reverse() } } }
                    ToolbarItem { EditButton() }
                }
        }
    }

    @ViewBuilder private var styled: some View {
        switch style {
        case "plain": list.listStyle(.plain)
        case "sidebar": list.listStyle(.sidebar)
        default: list.listStyle(.insetGrouped)
        }
    }

    private var list: some View {
        List(selection: $chosen) {
            Section("不能移") {
                row("fixed").tag("fixed")
                NavigationLink(value: "fixed-link") { row("fixed-link") }
                DisclosureGroup(isExpanded: $isOpen) {
                    Text("inside").tag("inside")
                } label: {
                    row("group")
                }
                Text("ios").tag("ios")
                NavigationLink(value: "ios-link") { Text("ios-link") }
                row("no-choice").selectionDisabled()
            }
            Section("可以移") {
                ForEach(names, id: \.self) { movable($0) }
                    .onMove { names.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { names.remove(atOffsets: $0) }
            }
        }
    }

    @ViewBuilder private func movable(_ name: String) -> some View {
        switch name {
        case "link": NavigationLink(value: name) { row(name) }
        case "tag": ItemRow(name, subtitle: note, tag: Tag("草稿")) { Avatar(.symbol("leaf"), shape: .thing) }
        case "button":
            ItemRow(name, subtitle: note) {
                Avatar(.symbol("leaf"), shape: .thing)
            } trailing: {
                Button("回覆") {}
            }
        default: row(name)
        }
    }

    private func row(_ name: String) -> some View {
        ItemRow(name, subtitle: note, value: "9:30") { Avatar(.symbol("leaf"), shape: .thing) }
    }
}

/// Trial: many links below segments, to see where a tap is not heard.
struct TrialBar: View {
    /// `none`, `native` or `ours`.
    let bar: String
    @State private var part = 0

    var body: some View {
        NavigationStack {
            page
                .navigationTitle("試驗")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder private var page: some View {
        switch bar {
        case "native":
            list.safeAreaBar(edge: .top) { segments.pickerStyle(.segmented).padding(.horizontal, 20).padding(.bottom, 10) }
        case "ours":
            list.segmentedBar { segments }
        default:
            list
        }
    }

    private var segments: some View {
        Picker("內容", selection: $part) {
            Text("甲").tag(0)
            Text("乙").tag(1)
        }
    }

    private var list: some View {
        List {
            ForEach(10..<50) { number in
                NavigationLink("列\(number)") { Text("頁\(number)").navigationTitle("頁\(number)") }
            }
        }
    }
}

/// Trial: writes down where iOS has the open row and what it draws behind it, each time that changes. The test can leave a
/// command in another file: another text size, a narrow window, one way to put the ground right, or what is under a finger.
@MainActor
enum TrialProbe {
    private static let folder: URL? = {
        let environment = ProcessInfo.processInfo.environment
        return (environment["SPEC_RECORDER_OUTPUT"] ?? environment["TRIAL_OUTPUT"])
            .map { URL(fileURLWithPath: $0).deletingLastPathComponent() }
    }()
    private static var last = ""
    private static var (all, allBefore) = ("", "")
    private static let start = Date()
    private static var scenes: [UIWindowScene] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    }

    static func watch() async {
        guard let folder else { return }
        last = ""
        for window in scenes.flatMap(\.windows) where !(window.gestureRecognizers ?? []).contains(where: { $0 is TouchLog }) {
            window.addGestureRecognizer(TouchLog())
        }
        for scene in scenes { change(scene, "large") }
        while !Task.isCancelled {
            let request = folder.appending(path: "trial-command.txt")
            let command = (try? String(contentsOf: request, encoding: .utf8)) ?? ""
            if !command.isEmpty {
                try? FileManager.default.removeItem(at: request)
                for scene in scenes { change(scene, command) }
            }
            var lines: [String] = []
            all = ""
            if command.hasPrefix("hit") { lines = scenes.flatMap { hit(in: $0, command) } }
            for window in scenes.flatMap(\.windows) { look(in: window, way: command, lines: &lines) }
            if all != allBefore {
                allBefore = all
                TrialLog.say("ROWS\n" + all)
            }
            let now = lines.joined(separator: "\n")
            if now != last || !command.isEmpty {
                last = now
                let time = String(format: "%.2f", -start.timeIntervalSinceNow)
                write("@ \(time) \(command)\n\(now)\n", to: folder.appending(path: "trial.txt"))
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private static func change(_ scene: UIWindowScene, _ command: String) {
        switch command {
        case "larger": scene.traitOverrides.preferredContentSizeCategory = .extraExtraExtraLarge
        case "large": scene.traitOverrides.preferredContentSizeCategory = .large
        case "narrow", "phone", "wide":
            guard let window = scene.keyWindow else { return }
            var frame = scene.effectiveGeometry.coordinateSpace.bounds
            if command == "narrow" { frame.size.width = 700 }
            if command == "phone" {
                frame.size.width = 400
                scene.traitOverrides.horizontalSizeClass = .compact
            } else {
                scene.traitOverrides.remove(UITraitHorizontalSizeClass.self)
            }
            window.frame = frame
        default: break
        }
    }

    /// The views from the one that gets the touch up to the window.
    private static func hit(in scene: UIWindowScene, _ command: String) -> [String] {
        let numbers = command.split(separator: " ").compactMap { Double(String($0)) }
        guard numbers.count == 2, let window = scene.keyWindow else { return [] }
        var lines = ["window \(place(window.frame))"]
        var view = window.hitTest(CGPoint(x: numbers[0], y: numbers[1]), with: nil)
        while let current = view {
            let gestures = (current.gestureRecognizers ?? []).map { String(describing: type(of: $0)) }
            lines.append("  \(type(of: current)) \(place(current.convert(current.bounds, to: window))) \(gestures)")
            view = current.superview
        }
        return lines
    }

    private static func write(_ text: String, to file: URL) {
        if let handle = try? FileHandle(forWritingTo: file) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(text.utf8))
            try? handle.close()
        } else {
            try? Data(text.utf8).write(to: file)
        }
    }

    private static func look(in view: UIView, way: String, lines: inout [String]) {
        if let list = view as? UICollectionView {
            for cell in list.visibleCells.sorted(by: { $0.frame.minY < $1.frame.minY }).prefix(5) where list.bounds.width < 500 {
                let lines = cell.subviews.filter { $0.frame.height < 2 && $0.frame.width > 100 }.map { place($0.frame) }
                all += " row \(place(cell.frame)) content \(place(cell.contentView.frame)) lines \(lines.joined(separator: " "))\n"
            }
            for cell in list.visibleCells where cell.isSelected && cell.bounds.height > 60 {
                repair(cell, in: list, way: way)
                let (width, height) = (number(list.bounds.width), number(list.bounds.height))
                lines.append("list \(width) x \(height) offset \(number(list.contentOffset.y))")
                lines.append("cell \(place(cell.frame)) on the display \(place(cell.layer.presentation()?.frame)) \(keys(cell.layer))")
                for part in cell.subviews where part !== cell.contentView {
                    describe(part, in: cell, depth: 1, lines: &lines)
                }
                for other in list.subviews where !(other is UICollectionReusableView) && other.frame.height > 60 {
                    lines.append("  beside \(type(of: other)) \(place(other.frame)) hidden \(other.isHidden)")
                }
            }
        }
        for part in view.subviews { look(in: part, way: way, lines: &lines) }
    }

    /// `shown` is where it is on the display now, counted from the corner of the cell.
    private static func describe(_ view: UIView, in cell: UIView, depth: Int, lines: inout [String]) {
        guard depth < 5 else { return }
        let color = view.backgroundColor.map { $0.cgColor.alpha > 0 ? "filled" : "clear" } ?? "none"
        let space = String(repeating: "  ", count: depth)
        let layer = view.layer.presentation() ?? view.layer
        let shown = layer.convert(layer.bounds, to: cell.layer.presentation() ?? cell.layer)
        lines.append("\(space)\(type(of: view)) \(place(view.frame)) shown \(place(shown)) \(color) \(keys(view.layer))")
        for part in view.subviews { describe(part, in: cell, depth: depth + 1, lines: &lines) }
    }

    private static func repair(_ cell: UICollectionViewCell, in list: UICollectionView, way: String) {
        switch way {
        case "1":
            cell.setNeedsLayout()
            cell.layoutIfNeeded()
        case "2":
            cell.setNeedsUpdateConfiguration()
        case "3":
            cell.invalidateIntrinsicContentSize()
        case "4":
            list.collectionViewLayout.invalidateLayout()
        default:
            break
        }
    }

    private static func place(_ frame: CGRect?) -> String {
        guard let frame else { return "nowhere" }
        return "[\(number(frame.minX)), \(number(frame.minY)), \(number(frame.width)), \(number(frame.height))]"
    }

    private static func number(_ value: CGFloat) -> String { String(format: "%.1f", Double(value)) }

    private static func keys(_ layer: CALayer) -> String {
        let keys = layer.animationKeys() ?? []
        return keys.isEmpty ? "" : "moving " + keys.joined(separator: "+")
    }
}

/// Trial: writes down where and when a finger arrives, and what the list under it does at that moment. It takes nothing.
final class TouchLog: UIGestureRecognizer {
    convenience init() {
        self.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { tell("began", touches) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { tell("ended", touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { tell("cancelled", touches) }

    private func tell(_ what: String, _ touches: Set<UITouch>) {
        guard let window = view, let touch = touches.first else { return }
        let point = touch.location(in: window)
        var under = touch.view
        while let current = under, !(current is UIScrollView) { under = current.superview }
        var list = "no list"
        if let scroll = under as? UIScrollView {
            let shown = scroll.layer.presentation()?.bounds.minY ?? 0
            list = "list at \(scroll.contentOffset.y), shown \(shown), dragging \(scroll.isDragging), slowing \(scroll.isDecelerating)"
                + ", moving \(scroll.layer.animationKeys() ?? [])"
        }
        TrialLog.say("TOUCH \(what) at \(point.x), \(point.y) on \(touch.view.map { "\(type(of: $0))" } ?? "nothing"), \(list)")
    }
}
