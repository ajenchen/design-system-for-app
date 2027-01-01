import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Only a trial, and goes away with its answer: who hears two fingers over something that scrolls. The same page for every way
/// of listening, as the first page and as one that a `NavigationStack` has pushed. What is heard stands in one line at the
/// bottom, and `testTwoFingers` reads it.
struct TwoFingersPage: View {
    @State private var number = 0

    var body: some View {
        let trial = Trial.all[number % Trial.all.count]
        TrialStack(trial: trial) { number += 1 }.id(trial.name)
    }
}

/// One way of listening on one kind of page.
private struct Trial {
    enum Way: String, CaseIterable {
        /// `MagnifyGesture` with each of the three modifiers.
        case gesture, simultaneous, highPriority
        /// The second of them. Nothing scrolls meanwhile, and what is below the fingers grows.
        case simultaneousHolds
        /// `UIPinchGestureRecognizer`, which lets others recognize at the same time, and the same with what the one above does.
        case recognizer, recognizerHolds
        /// The same recognizer on the `UIScrollView`, with nothing of SwiftUI between them.
        case onScrollView

        var holds: Bool { self == .simultaneousHolds || self == .recognizerHolds }
    }

    let way: Way, isPushed: Bool, isPaged: Bool

    var name: String { "\(isPaged ? "pages" : "list") \(isPushed ? "pushed" : "first") \(way.rawValue)" }

    static let all = [(false, false), (true, false), (true, true)].flatMap { isPushed, isPaged in
        Way.allCases.map { Trial(way: $0, isPushed: isPushed, isPaged: isPaged) }
    }
}

/// What one page has heard since the first finger came down.
@MainActor @Observable
private final class Heard {
    var began = 0
    var changes = 0
    var ended = 0
    var last: CGFloat = 1
    var taps = 0

    func hear(_ times: CGFloat) {
        if changes == 0 { began += 1 }
        changes += 1
        last = times
    }

    func forget() { (began, changes, ended, last, taps) = (0, 0, 0, 1, 0) }

    var line: String { "began \(began) changes \(changes) last \(String(format: "%.2f", last)) ended \(ended) taps \(taps)" }
}

/// What has come down on the window, whoever hears it.
@MainActor @Observable
private final class Fingers {
    /// How often a first finger has come down. Without it nobody could tell that nothing has come from what came before.
    var times = 0
    var most = 0
    var moves = 0
    var places: [CGPoint] = []

    var line: String {
        "touch \(times): fingers \(most) moves \(moves) at \(places.map { "(\(Int($0.x)),\(Int($0.y)))" }.joined(separator: " "))"
    }
}

private struct TrialStack: View {
    let trial: Trial
    let next: () -> Void

    @State private var path: [Int]
    @State private var below = Heard()
    @State private var above = Heard()
    @State private var fingers = Fingers()

    init(trial: Trial, next: @escaping () -> Void) {
        self.trial = trial
        self.next = next
        _path = State(initialValue: trial.isPushed ? [1] : [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            page(below).navigationDestination(for: Int.self) { _ in page(above) }
        }
        .background(WindowListener(fingers: fingers) {
            below.forget()
            above.forget()
        })
        .overlay(alignment: .bottom) { HeardLine(name: trial.name, fingers: fingers, below: below, above: above) }
    }

    private func page(_ heard: Heard) -> some View {
        TrialPage(trial: trial, heard: heard)
            .navigationTitle(trial.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Next") { next() } } }
    }
}

/// A view of its own: what is counted changes with every move, and would make the page with its gestures anew each time.
private struct HeardLine: View {
    let name: String
    let fingers: Fingers
    let below: Heard, above: Heard

    var body: some View {
        Text(verbatim: "\(name) | \(fingers.line) | first page: \(below.line) | pushed page: \(above.line)")
            .font(.caption2)
            .accessibilityIdentifier("heard")
            .allowsHitTesting(false)
    }
}

private struct TrialPage: View {
    let trial: Trial
    let heard: Heard

    /// How high a box was when two fingers came down, and how high they want it now.
    private struct Pinch { let first: CGFloat, asked: CGFloat }

    @State private var height: CGFloat = 120
    /// Of the recognizer, which has no `GestureState`.
    @State private var first: CGFloat?
    @GestureState private var pinch: Pinch?

    var body: some View {
        listening
            .onChange(of: pinch?.asked) { if let asked = pinch?.asked, trial.way.holds { height = asked } }
    }

    @ViewBuilder private var listening: some View {
        switch trial.way {
        case .gesture: scroll.gesture(magnify)
        case .simultaneous, .simultaneousHolds: scroll.simultaneousGesture(magnify)
        case .highPriority: scroll.highPriorityGesture(magnify)
        case .recognizer, .recognizerHolds: scroll.gesture(PinchRecognizer { hear($0, $1) })
        case .onScrollView: scroll
        }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .updating($pinch) { [now = height] value, pinch, _ in
                let first = pinch?.first ?? now
                pinch = Pinch(first: first, asked: min(max(first * value.magnification, 60), 330))
            }
            .onChanged { heard.hear($0.magnification) }
            .onEnded { _ in heard.ended += 1 }
    }

    private func hear(_ state: UIGestureRecognizer.State, _ times: CGFloat) {
        switch state {
        case .began, .changed:
            heard.hear(times)
            guard trial.way.holds else { return }
            let from = first ?? height
            first = from
            height = min(max(from * times, 60), 330)
        default:
            heard.ended += 1
            first = nil
        }
    }

    private var scroll: some View {
        ScrollView(trial.isPaged ? .horizontal : .vertical) {
            Group {
                if trial.isPaged {
                    LazyHStack(spacing: 0) { ForEach(0..<6, id: \.self) { boxes($0).containerRelativeFrame(.horizontal) } }
                        .scrollTargetLayout()
                } else {
                    VStack(spacing: 0) { ForEach(0..<6, id: \.self) { boxes($0) } }
                }
            }
            .background { if trial.way == .onScrollView { PinchOnScrollView { hear($0, $1) } } }
        }
        .modifier(StopsAtPages(isPaged: trial.isPaged))
        .scrollDisabled(trial.way.holds && (pinch != nil || first != nil))
        .safeAreaBar(edge: .top, spacing: 0) { Text(verbatim: "1 2 3 4 5 6 7").frame(maxWidth: .infinity).padding(4) }
    }

    /// Three rows of seven buttons, each as wide as a column.
    private func boxes(_ part: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        Button { heard.taps += 1 } label: {
                            Text(verbatim: "\(part * 21 + row * 7 + column + 1)")
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(height: height)
                .border(.separator)
            }
        }
    }
}

private struct StopsAtPages: ViewModifier {
    let isPaged: Bool

    func body(content: Content) -> some View {
        if isPaged { content.scrollTargetBehavior(.paging) } else { content }
    }
}

/// Lets whatever scrolls recognize at the same time:
/// https://developer.apple.com/documentation/uikit/uigesturerecognizerdelegate/gesturerecognizer(_:shouldrecognizesimultaneouslywith:)
private final class Together: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool { true }
}

/// https://developer.apple.com/documentation/swiftui/uigesturerecognizerrepresentable
private struct PinchRecognizer: UIGestureRecognizerRepresentable {
    let hear: (UIGestureRecognizer.State, CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Together { Together() }

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let recognizer = UIPinchGestureRecognizer()
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPinchGestureRecognizer, context: Context) {
        hear(recognizer.state, recognizer.scale)
    }
}

/// Lies in what scrolls, goes up until it finds it, and listens there.
private struct PinchOnScrollView: UIViewRepresentable {
    let hear: (UIGestureRecognizer.State, CGFloat) -> Void

    final class Inside: UIView {
        var hear: (UIGestureRecognizer.State, CGFloat) -> Void = { _, _ in }
        private let together = Together()
        private var recognizer: UIPinchGestureRecognizer?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, recognizer == nil else { return }
            guard let scrollView = sequence(first: self as UIView, next: \.superview).first(where: { $0 is UIScrollView }) else { return }
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched))
            pinch.delegate = together
            scrollView.addGestureRecognizer(pinch)
            recognizer = pinch
        }

        @objc private func pinched(_ recognizer: UIPinchGestureRecognizer) { hear(recognizer.state, recognizer.scale) }
    }

    func makeUIView(context: Context) -> Inside { Inside() }

    func updateUIView(_ view: Inside, context: Context) { view.hear = hear }
}

/// Counts the fingers on the window, and takes nothing from anybody.
private struct WindowListener: UIViewRepresentable {
    let fingers: Fingers
    let onFirst: () -> Void

    final class Inside: UIView {
        let listener = Listener(target: nil, action: nil)

        override func didMoveToWindow() {
            super.didMoveToWindow()
            listener.view?.removeGestureRecognizer(listener)
            window?.addGestureRecognizer(listener)
        }
    }

    final class Listener: UIGestureRecognizer {
        var fingers: Fingers?
        var onFirst: () -> Void = {}
        private var down = 0

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if down == 0 {
                onFirst()
                fingers?.times += 1
                fingers?.most = 0
                fingers?.moves = 0
                fingers?.places = []
            }
            down += touches.count
            fingers?.most = max(fingers?.most ?? 0, down)
            fingers?.places += touches.map { $0.location(in: nil) }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { fingers?.moves += 1 }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { leave(touches) }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { leave(touches) }

        private func leave(_ touches: Set<UITouch>) {
            fingers?.places += touches.map { $0.location(in: nil) }
            down -= touches.count
            if down <= 0 { state = .failed }
        }

        override func reset() {
            super.reset()
            down = 0
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }

    func makeUIView(context: Context) -> Inside {
        let view = Inside()
        view.listener.cancelsTouchesInView = false
        view.listener.delaysTouchesEnded = false
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: Inside, context: Context) {
        view.listener.fingers = fingers
        view.listener.onFirst = onFirst
    }
}
