@testable import AppDesignSystem
import SwiftUI
import UIKit

/// Trial: pages that go through many cases by themselves and write down where everything stands.
enum Trial {
    @MainActor @ViewBuilder
    static func page(_ name: String) -> some View {
        switch name {
        case "trial/margins": TrialWalk(steps: MarginCase.all.map { one in TrialStep(name: one.name) { AnyView(MarginPage(one: one)) } })
        case "trial/unread": TrialWalk(steps: UnreadCase.all.map { one in TrialStep(name: one.name) { AnyView(UnreadPage(one: one)) } })
        case "trial/undo": UndoTrial()
        default: WheelTrial()
        }
    }
}

// MARK: What is written down

@MainActor
enum TrialNotes {
    static var frames: [String: CGRect] = [:]
    private static let folder = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"]
        .map { URL(fileURLWithPath: $0).deletingLastPathComponent() }
    private static let file = folder?.appending(path: "trial.txt")

    static var mayBegin: Bool {
        (folder?.appending(path: "trial-go.txt")).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    static func write(_ line: String) {
        guard let file else { return }
        let data = Data((line + "\n").utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            try? data.write(to: file)
        }
    }

    static func number(_ value: CGFloat) -> String { String(format: "%.1f", Double(value)) }

    static func across(_ frame: CGRect) -> String { "\(number(frame.minX))…\(number(frame.maxX))" }

    private static func edges(_ edges: NSDirectionalEdgeInsets) -> String { "\(number(edges.leading))/\(number(edges.trailing))" }

    private static func edges(_ edges: UIEdgeInsets) -> String { "\(number(edges.left))/\(number(edges.right))" }

    /// All that SwiftUI told, and what UIKit knows of each list.
    static func writeAll(_ title: String) {
        write("WAYS \(title)")
        for name in frames.keys.sorted() { write("  \(name) \(across(frames[name] ?? .zero))") }
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        for window in windows { look(in: window, window) }
    }

    private static func look(in view: UIView, _ window: UIWindow) {
        if let list = view as? UICollectionView {
            write(words(of: list, in: window).joined(separator: " "))
            for cell in list.visibleCells.sorted(by: { $0.frame.minY < $1.frame.minY }) {
                write(words(of: cell, in: window).joined(separator: " "))
            }
            return
        }
        for part in view.subviews { look(in: part, window) }
    }

    private static func words(of list: UICollectionView, in window: UIWindow) -> [String] {
        var words = ["  LIST", across(list.convert(list.bounds, to: window))]
        words += ["safe", edges(list.safeAreaInsets), "margins", edges(list.directionalLayoutMargins)]
        words += ["inset", edges(list.contentInset), "adjusted", edges(list.adjustedContentInset)]
        guard let page = list.controllerAround else { return words }
        words += ["page", edges(page.systemMinimumLayoutMargins), "page safe", edges(page.view.safeAreaInsets)]
        return words
    }

    private static func words(of cell: UICollectionViewCell, in window: UIWindow) -> [String] {
        var lines: [CGRect] = []
        separators(in: cell, to: window, &lines)
        let content = cell.contentView
        var words = ["    ROW", across(cell.convert(cell.bounds, to: window)), "y", number(cell.frame.minY)]
        words += ["margins", edges(content.directionalLayoutMargins), "cell", edges(cell.directionalLayoutMargins)]
        words += ["safe", edges(cell.safeAreaInsets), "content", across(content.convert(content.bounds, to: window))]
        words += ["style", "\(cell.traitCollection.listEnvironment.rawValue)", "line"]
        return words + lines.map { across($0) }
    }

    private static func separators(in view: UIView, to window: UIWindow, _ found: inout [CGRect]) {
        for part in view.subviews {
            if String(describing: type(of: part)).contains("Separator"), !part.isHidden {
                found.append(part.convert(part.bounds, to: window))
            }
            separators(in: part, to: window, &found)
        }
    }
}

private extension View {
    func noted(_ name: String) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { TrialNotes.frames[name] = $0 }
    }
}

private struct TrialStep {
    let name: String
    let page: @MainActor () -> AnyView
}

/// One case after the other.
private struct TrialWalk: View {
    let steps: [TrialStep]
    @State private var step = 0

    var body: some View {
        ZStack { steps[step].page().id(step) }
            .task {
                // The test turns the device before.
                while !TrialNotes.mayBegin {
                    try? await Task.sleep(for: .milliseconds(100))
                    guard !Task.isCancelled else { return }
                }
                for one in steps.indices {
                    TrialNotes.frames = [:]
                    step = one
                    try? await Task.sleep(for: .seconds(1.3))
                    guard !Task.isCancelled else { return }
                    TrialNotes.writeAll(steps[one].name)
                }
                TrialNotes.write("END")
            }
    }
}

// MARK: Which margins a list gets

private struct MarginCase {
    enum Side: String { case plain, cards, photos, wide, color, nothing }

    let left: Side, right: Side, hasBar: Bool, isOurs: Bool

    var name: String { "margins \(left)|\(right)\(hasBar ? " bar" : "") \(isOurs ? "ours" : "ios")" }

    static let all: [MarginCase] = {
        let pairs: [(Side, Side, Bool)] = [
            (.plain, .nothing, false), (.photos, .nothing, false), (.wide, .nothing, false), (.cards, .nothing, false),
            (.plain, .nothing, true), (.photos, .nothing, true), (.wide, .nothing, true), (.cards, .nothing, true),
            (.plain, .color, false), (.photos, .color, false), (.wide, .color, false), (.cards, .color, false),
            (.color, .plain, false), (.color, .photos, false), (.color, .wide, false), (.color, .cards, false),
            (.plain, .cards, false), (.cards, .plain, false), (.plain, .plain, false), (.cards, .cards, false),
        ]
        return pairs.flatMap { pair in
            [false, true].map { MarginCase(left: pair.0, right: pair.1, hasBar: pair.2, isOurs: $0) }
        }
    }()
}

private struct MarginPage: View {
    let one: MarginCase

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                half("left", one.left)
                if one.right != .nothing { half("right", one.right) }
            }
            .navigationTitle("試驗")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder private func half(_ name: String, _ side: MarginCase.Side) -> some View {
        switch side {
        case .plain, .photos, .wide: withBar(margins(list(name, side)).listStyle(.plain))
        case .cards: withBar(margins(list(name, side)).listStyle(.insetGrouped))
        case .color: Color.gray
        case .nothing: EmptyView()
        }
    }

    @ViewBuilder private func margins(_ list: List<Never, some View>) -> some View {
        if one.isOurs { list.columnMargins() } else { list }
    }

    @ViewBuilder private func withBar(_ list: some View) -> some View {
        if one.hasBar { list.safeAreaBar(edge: .bottom) { Text("橫條").padding() } } else { list }
    }

    private func list(_ name: String, _ side: MarginCase.Side) -> List<Never, some View> {
        List {
            Text("器材").frame(maxWidth: .infinity, alignment: .leading).noted("\(name) words")
            ForEach(0..<4) { number in
                switch side {
                // Every row goes to the edges.
                case .photos: Color.teal.frame(height: 60).noted("\(name) own \(number)").listRowInsets(EdgeInsets())
                // Every row begins further inside.
                case .wide:
                    Color.teal.frame(height: 60).noted("\(name) own \(number)")
                        .listRowInsets(EdgeInsets(top: 0, leading: 60, bottom: 0, trailing: 60))
                default: Text("第\(number)列")
                }
            }
        }
    }
}

// MARK: The room before what is not read

private struct UnreadCase {
    enum Place: String, CaseIterable { case plain, cards, sidebar, column }
    /// `row`: our row. `insets`: `listRowInsets` around a row of iOS. `inside`: the same, written in the row. `inStack`: in
    /// a `ZStack` in the row. `ios`: nothing.
    enum Way: String, CaseIterable { case ios, row, insets, inside, inStack }

    let place: Place, way: Way, hasBar: Bool

    var name: String { "unread \(place) \(way)\(hasBar ? " bar" : "")" }

    static let all: [UnreadCase] = [false, true].flatMap { hasBar in
        Place.allCases.flatMap { place in Way.allCases.map { UnreadCase(place: place, way: $0, hasBar: hasBar) } }
    }
}

private struct UnreadPage: View {
    let one: UnreadCase

    var body: some View {
        switch one.place {
        case .plain: NavigationStack { withBar(list.columnMargins().listStyle(.plain)).navigationTitle("試驗") }
        case .cards: NavigationStack { withBar(list.columnMargins().listStyle(.insetGrouped)).navigationTitle("試驗") }
        case .sidebar:
            NavigationSplitView { withBar(list.listStyle(.sidebar)).navigationTitle("試驗") } detail: { Color.gray }
        case .column:
            NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: .constant(.content)) {
                Color.gray
            } content: {
                withBar(list.columnMargins().listStyle(.plain)).navigationTitle("試驗")
            } detail: {
                Color.gray
            }
        }
    }

    @ViewBuilder private func withBar(_ list: some View) -> some View {
        if one.hasBar { list.safeAreaBar(edge: .bottom) { Text("橫條").padding() } } else { list }
    }

    private var list: List<Never, some View> {
        List {
            ForEach(0..<3) { number in
                switch one.way {
                case .row:
                    ItemRow("林以澄", subtitle: "望遠鏡可以多借兩天嗎？", isUnread: number == 0) { picture(number) }
                case .ios: plain(number)
                case .insets: plain(number).listRowInsets(.leading, 26)
                case .inside: InsetInside(content: plain(number))
                case .inStack: InsetInStack(content: plain(number))
                }
            }
            NavigationLink("沒有點的一列") { Text("頁") }
        }
    }

    private func picture(_ number: Int) -> some View {
        Circle().fill(.teal).frame(width: 40, height: 40).noted("picture \(number)")
    }

    private func plain(_ number: Int) -> some View {
        Label { Text("林以澄").noted("words \(number)") } icon: { picture(number) }
    }
}

private struct InsetInside<Content: View>: View {
    let content: Content

    var body: some View { content.listRowInsets(.leading, 26) }
}

private struct InsetInStack<Content: View>: View {
    let content: Content

    var body: some View { ZStack(alignment: .leading) { InsetInside(content: content) } }
}

// MARK: A page below one that fills the screen

private struct UndoTrial: View {
    @State private var names = ["露營燈", "帳篷"]
    @State private var undos: [Undo] = []
    @State private var isOpen = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(names, id: \.self) { Text($0) }
                Button("移除投影機") { undos.append(Undo("移除") { names.append("投影機") }) }
                Button("全螢幕") { isOpen = true }
            }
            .navigationTitle("喜好項目")
            .undoButton($undos)
        }
        .fullScreenCover(isPresented: $isOpen) {
            NavigationStack {
                Text("借用規則").toolbar { ToolbarItem(placement: .cancellationAction) { Button("關閉規則") { isOpen = false } } }
            }
        }
        .onChange(of: names) { TrialNotes.write("WAYS undo: taken back, full screen \(isOpen)") }
    }
}

// MARK: Two columns that turn

private struct WheelTrial: View {
    @State private var range = RelativeRange(isPast: false, number: 1, unit: .day)

    var body: some View {
        Form {
            Text("範圍 \(range.filter.title())").accessibilityIdentifier("range")
            RelativeRangeWheel(range: $range)
        }
        .onChange(of: range) { TrialNotes.write("WAYS wheel: the app gets \(range)") }
        .task { await watch() }
    }

    private func watch() async {
        var last = "", start = Date.now
        while !Task.isCancelled {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            if let found = windows.compactMap({ wheel(in: $0) }).first {
                let now = "\((0..<3).map { found.selectedRow(inComponent: $0) })"
                if now != last {
                    TrialNotes.write("WAYS wheel \(TrialNotes.number(-start.timeIntervalSinceNow * 1_000)) ms: \(now)")
                    if last.isEmpty { start = .now }
                    last = now
                }
            }
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    private func wheel(in view: UIView) -> UIPickerView? {
        (view as? UIPickerView) ?? view.subviews.lazy.compactMap { wheel(in: $0) }.first
    }
}
