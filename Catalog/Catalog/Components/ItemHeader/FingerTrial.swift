import AppDesignSystem
import SwiftUI
import UIKit

/// Trial, not for the work branch: what moves a page of an open iPhone Duo by 127 at the third pull, and whether a list of
/// iOS alone ends the app when its rows are dragged again and again.
struct FingerPages: View {
    private let name: String

    init(name: String) {
        self.name = name
        ItemHeaderTrial.hasNoPlace = name == "finger/thing-without"
        if name != "finger/rows" { FingerLog.shared.start(name) }
    }

    var body: some View {
        switch name {
        case "finger/rows": SystemRows()
        case "finger/thing", "finger/thing-without": small(ItemHeaderExamples.example("thing"))
        case "finger/write": small(ItemHeaderExamples.example("write"))
        case "finger/ios": small(SystemHeader(hasPlace: false))
        case "finger/ios-place": small(SystemHeader(hasPlace: true))
        default: MissingExample(id: name)
        }
    }

    /// As `ExamplePage`.
    private func small(_ page: some View) -> some View {
        NavigationStack {
            page
                .navigationTitle("ItemHeader")
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// The page about one thing from iOS alone. With `hasPlace` the bar is empty for as long as the name is seen, as `ItemHeader`
/// does it.
private struct SystemHeader: View {
    let hasPlace: Bool
    private let item = SampleData.equipment[0]
    @State private var isNameVisible = true

    var body: some View {
        List {
            Section {} header: {
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: item.symbol)
                        .font(.largeTitle)
                        .frame(width: 118, height: 118)
                        .background(Color.indigo.opacity(0.2), in: RoundedRectangle(cornerRadius: 26))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.name)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .onScrollVisibilityChange(threshold: 0.1) { if hasPlace { isNameVisible = $0 } }
                        Text("一次最多借7天").font(.subheadline)
                        Spacer()
                        Button("借用") {}.buttonStyle(.borderedProminent)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .listRowInsets([.horizontal, .bottom], 0)
            }
            Section {
                LabeledContent("狀態", value: "可借用")
                LabeledContent("取件地點", value: item.place.name)
                LabeledContent("開放時間", value: item.place.hours)
                LabeledContent("歸還日", value: "未設定")
            }
            Section("其他器材") {
                ForEach(SampleData.equipment.dropFirst()) { other in
                    HStack(spacing: 12) {
                        Image(systemName: other.symbol).frame(width: 45, height: 45)
                        VStack(alignment: .leading) {
                            Text(other.name)
                            Text(other.place.name).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if hasPlace, isNameVisible {
                ToolbarItem(placement: .principal) { Color.clear }
            }
        }
    }
}

/// `rows-edit` from iOS alone.
private struct SystemRows: View {
    @State private var messages = RowMessage.all
    @State private var chosen: Set<String> = []

    var body: some View {
        NavigationStack {
            List(selection: $chosen) {
                ForEach(messages) { message in
                    NavigationLink {
                        Text(message.text)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: message.symbol).frame(width: 45, height: 45)
                            VStack(alignment: .leading) {
                                Text(message.id)
                                Text(message.text).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onMove { messages.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { messages.remove(atOffsets: $0) }
            }
            .navigationTitle("訊息")
            .toolbar { EditButton() }
        }
    }
}

/// Writes down every move of the list, and what the finger and the bar did then. It goes into a file beside that of the
/// recorder, because words on the page would be laid out and read while the finger moves.
@MainActor
final class FingerLog: NSObject {
    static let shared = FingerLog()

    private let file = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"].map { URL(fileURLWithPath: $0 + ".finger.txt") }
    private var page = ""
    private var isLooking = false
    private weak var list: UICollectionView?
    private weak var bar: UINavigationBar?
    private var offset: NSKeyValueObservation?
    private var clock: CADisplayLink?
    private var place: CGFloat = 0
    private var surroundings = ""
    private var movedAt = Date.now
    private var lines: [String] = []
    private var written = 0
    private var stacks = 0

    func start(_ name: String) {
        page = name
        guard !isLooking else { return }
        isLooking = true
        Task {
            while !Task.isCancelled {
                look()
                write()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func look() {
        var lists: [UICollectionView] = [], bars: [UINavigationBar] = []
        func search(_ view: UIView) {
            if let list = view as? UICollectionView { lists.append(list) }
            if let bar = view as? UINavigationBar { bars.append(bar) }
            for one in view.subviews { search(one) }
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            if let window = scene.keyWindow { search(window) }
        }
        if bar == nil { bar = bars.first }
        guard let found = lists.max(by: { $0.bounds.height < $1.bounds.height }), found !== list else { return }
        list = found
        bar = bars.first
        place = found.contentOffset.y
        (lines, written, stacks) = ([], 0, 0)
        found.panGestureRecognizer.addTarget(self, action: #selector(finger))
        offset = found.observe(\.contentOffset) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.move() }
        }
        note("START \(page)")
    }

    private func move() {
        guard let list else { return }
        let step = list.contentOffset.y - place
        guard step != 0 else { return }
        place = list.contentOffset.y
        movedAt = .now
        note("MOVE \(Self.short(step))")
        // Who did it, when it is no finger and nothing that slows down, or further than a finger goes in one frame.
        let isByItself = !list.isTracking && !list.isDecelerating
        if abs(step) > 30 || (isByItself && stacks < 30) {
            stacks += 1
            let names = Thread.callStackSymbols.dropFirst(3).prefix(28).map { line in
                line.split(separator: " ", omittingEmptySubsequences: true).dropFirst(3).joined(separator: " ").prefix(90)
            }
            lines.append("STACK " + names.joined(separator: " < "))
        }
    }

    @objc private func finger(_ pan: UIPanGestureRecognizer) {
        switch pan.state {
        case .began:
            note("BEGAN")
            guard clock == nil else { return }
            let clock = CADisplayLink(target: self, selector: #selector(tick))
            clock.add(to: .main, forMode: .common)
            self.clock = clock
        case .changed: break
        default: note("ENDED \(pan.state.rawValue) speed \(Self.short(pan.velocity(in: nil).y))")
        }
    }

    /// What changes without a move of the list.
    @objc private func tick() {
        if around != surroundings { note("CHANGED") }
        if list?.isTracking != true, movedAt.timeIntervalSinceNow < -2 {
            clock?.invalidate()
            clock = nil
        }
    }

    private var around: String {
        guard let list else { return "no list" }
        var bar = "no bar"
        if let found = self.bar, found.window != nil {
            let frame = found.convert(found.bounds, to: nil)
            let isHidden = (found.delegate as? UINavigationController)?.isNavigationBarHidden
            bar = "bar \(Self.short(frame.minY))-\(Self.short(frame.maxY)) alpha \(Self.short(found.alpha)) hidden \(found.isHidden)"
                + " \(isHidden.map { "\($0)" } ?? "-") place \(found.topItem?.titleView != nil)"
        }
        return "inset \(Self.short(list.adjustedContentInset.top)) own \(Self.short(list.contentInset.top)) safe"
            + " \(Self.short(list.safeAreaInsets.top)) high \(Self.short(list.contentSize.height)) \(bar)"
    }

    private func note(_ what: String) {
        guard let list else { return }
        let now = around
        let state = (list.isTracking ? "T" : "") + (list.isDragging ? "D" : "") + (list.isDecelerating ? "S" : "")
        let time = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1_000)
        // What is around it only when it is not the same any more.
        lines.append(
            "\(String(format: "%.3f", time)) \(what) to \(Self.short(list.contentOffset.y)) [\(state)]"
                + (now == surroundings ? "" : " \(now)")
        )
        surroundings = now
    }

    private func write() {
        guard let file, lines.count != written, list?.isTracking != true else { return }
        written = lines.count
        try? Data(lines.joined(separator: "\n").utf8).write(to: file, options: .atomic)
    }

    private static func short(_ number: CGFloat) -> String { String(format: "%.1f", number) }
}
