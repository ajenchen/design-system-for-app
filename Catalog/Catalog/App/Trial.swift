import AppDesignSystem
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Trial: `trial/finger/<scene>`, `trial/busy-hold/<scene>`, `trial/busy-drag/<scene>` and `trial/selection-<kind>`.
struct TrialScene: View {
    let name: String

    var body: some View {
        let parts = name.split(separator: "/", maxSplits: 2).map(String.init)
        if parts.count == 3 {
            Group {
                if parts[2] == "ios" { NavigationStack { TrialHeaderOfIOS() } } else { CatalogScene(parts[2]) }
            }
            .onAppear { TrialFrames.shared.start(busy: parts[1]) }
        } else {
            TrialSelection(isSet: name.hasSuffix("set"))
        }
    }
}

/// Trial: the page `ItemHeader/write` with nothing but what iOS has.
private struct TrialHeaderOfIOS: View {
    @State private var name = "屋頂菜園換土"
    @State private var day = SampleData.today

    var body: some View {
        List {
            VStack(alignment: .leading) {
                HStack {
                    Image(systemName: "leaf").foregroundStyle(.green)
                    TextField("標題", text: $name, axis: .vertical).font(.title2.bold())
                }
                Text("每個月第一個星期六").foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
            Section {
                DatePicker("日期", selection: $day, displayedComponents: .date)
                LabeledContent("集合地點", value: "東館屋頂")
            }
            Section("要借的器材") {
                ForEach(SampleData.equipment) { item in
                    Label {
                        Text(item.name)
                        Text(item.statusText).foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: item.symbol)
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Trial: whether iOS tells a list about a tap on the row that is open already.
private struct TrialSelection: View {
    let isSet: Bool
    @State private var open: Int?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            Group {
                if isSet { List(selection: several) { rows } } else { List(selection: one) { rows } }
            }
            .navigationTitle("試驗")
        } detail: {
            Text(open.map { "頁\($0)" } ?? "沒有")
        }
        .onChange(of: width, initial: true) {
            TrialLog.say("WIDTH \(width == .regular ? "regular" : "compact"), open \(String(describing: open))")
            if width == .regular, open == nil { open = 1 }
        }
    }

    private var rows: some View {
        ForEach(1..<7) { number in NavigationLink(value: number) { Text("列\(number)") } }
    }

    private var several: Binding<Set<Int>> {
        Binding { Set([open].compactMap(\.self)) } set: { ids in
            TrialLog.say("SET \(ids.sorted()), open \(String(describing: open))")
            open = ids.first
        }
    }

    private var one: Binding<Int?> {
        Binding { open } set: { id in
            TrialLog.say("SET \(String(describing: id)), open \(String(describing: open))")
            open = id
        }
    }
}

/// Trial: what the app has to tell the test, in a file beside that of the recorder.
@MainActor
enum TrialLog {
    static let file = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"]
        .map { URL(fileURLWithPath: $0).deletingLastPathComponent().appending(path: "trial-log.txt") }
    private static let queue = DispatchQueue(label: "trial-log")

    static func say(_ text: String) {
        write([String(format: "%.3f ", CACurrentMediaTime()) + text])
    }

    /// Not on the main thread, which is what is measured.
    static func write(_ lines: [String]) {
        guard let file else { return }
        let data = Data((lines.joined(separator: "\n") + "\n").utf8)
        queue.async {
            if let handle = try? FileHandle(forWritingTo: file) {
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                try? handle.close()
            } else {
                try? data.write(to: file)
            }
        }
    }
}

/// Trial: the list of the page in each frame in which something changes, and each touch on it. All times are those of the
/// Mac, so the test has the same.
@MainActor
final class TrialFrames: NSObject {
    static let shared = TrialFrames()
    /// `finger`, or when the main thread does nothing else: `busy-hold` while the finger rests, `busy-drag` from its start.
    private(set) var busy = ""
    private var link: CADisplayLink?
    private weak var list: UICollectionView?
    private var lines: [String] = []
    private var (lastFrame, lastLook) = (0.0, 0.0)
    private var lastState = ""

    func start(busy: String) {
        self.busy = busy
        list = nil
        guard link == nil else { return }
        link = CADisplayLink(target: self, selector: #selector(frame))
        link?.add(to: .main, forMode: .common)
    }

    func say(_ text: String) { lines.append(String(format: "%.3f ", CACurrentMediaTime()) + text) }

    @objc private func frame(_ link: CADisplayLink) {
        let now = CACurrentMediaTime(), gap = now - lastFrame
        lastFrame = now
        if self.list?.window == nil, now - lastLook > 0.2 {
            lastLook = now
            find()
        }
        guard let list else { return }
        let speed = list.panGestureRecognizer.velocity(in: nil).y
        var below: CGFloat = -1
        if let root = list.window?.rootViewController, let bar = Self.bar(in: root) { below = bar.convert(bar.bounds, to: nil).maxY }
        let places = String(format: "y %.2f inset %.1f bar %.1f", list.contentOffset.y, list.adjustedContentInset.top, below)
        let state = "\(places) tracking \(list.isTracking) dragging \(list.isDragging) slowing \(list.isDecelerating)"
        // More than two frames of 60 in a second.
        if state != lastState || gap > 0.04 {
            lastState = state
            say(String(format: "FRAME gap %.3f speed %.1f ", gap, speed) + state)
        } else if !list.isTracking, !lines.isEmpty {
            TrialLog.write(lines)
            lines = []
        }
    }

    private func find() {
        let windows = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }
        for window in windows {
            guard let found = Self.list(in: window) else { continue }
            list = found
            found.panGestureRecognizer.addTarget(self, action: #selector(pan))
            if !(window.gestureRecognizers ?? []).contains(where: { $0 is TrialTouches }) {
                window.addGestureRecognizer(TrialTouches())
            }
            say("LIST \(found.frame)")
        }
    }

    @objc private func pan(_ pan: UIPanGestureRecognizer) {
        // 1 began, 2 changed, 3 ended, 4 cancelled.
        say(String(format: "PAN %ld speed %.1f moved %.1f", pan.state.rawValue, pan.velocity(in: nil).y, pan.translation(in: nil).y))
    }

    private static func list(in view: UIView) -> UICollectionView? {
        if let list = view as? UICollectionView { return list }
        for part in view.subviews { if let found = Self.list(in: part) { return found } }
        return nil
    }

    private static func bar(in page: UIViewController) -> UINavigationBar? {
        if let pages = page as? UINavigationController { return pages.navigationBar }
        for child in page.children { if let found = Self.bar(in: child) { return found } }
        return nil
    }
}

/// Trial: when the finger was where, and when the app heard of it. It takes nothing away from others.
final class TrialTouches: UIGestureRecognizer {
    private var begin = CGPoint.zero
    private var wasBusy = false

    convenience init() {
        self.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        begin = touches.first?.location(in: nil) ?? .zero
        wasBusy = false
        tell("began", touches, event)
        if TrialFrames.shared.busy == "busy-drag" { work() }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        tell("moved", touches, event)
        let place = touches.first?.location(in: nil) ?? begin
        if TrialFrames.shared.busy == "busy-hold", abs(place.y - begin.y) > 27 { work() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        tell("ended", touches, event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        tell("cancelled", touches, event)
    }

    /// Longer than the finger rests.
    private func work() {
        guard !wasBusy else { return }
        wasBusy = true
        Task { @MainActor in self.wait() }
    }

    private func wait() {
        TrialFrames.shared.say("BUSY from here")
        usleep(1_600_000)
        TrialFrames.shared.say("BUSY to here")
    }

    private func tell(_ what: String, _ touches: Set<UITouch>, _ event: UIEvent) {
        guard let touch = touches.first else { return }
        let all = event.coalescedTouches(for: touch) ?? [touch]
        let places = all.map { String(format: "%.3f at %.1f", $0.timestamp, $0.location(in: nil).y) }
        TrialFrames.shared.say("TOUCH \(what): \(places.joined(separator: ", "))")
    }
}
