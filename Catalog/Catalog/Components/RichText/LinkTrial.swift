import AppDesignSystem
import Combine
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Temporary: while somebody writes, a finger on a link brings the menu. Does it stay? The text view of iOS is above
/// ours, and between them is the one of iOS with a bar above the keyboard, as ours has it.
struct LinkTrial: View {
    @State private var ours = LinkTrial.text("借用須知在這裡，也可以直接問櫃台。", link: "借用須知")
    @State private var shown = ""

    private static let watched: [(Notification.Name, String)] = [
        (UITextView.textDidBeginEditingNotification, "writes"),
        (UITextView.textDidEndEditingNotification, "writes no more"),
        (UIResponder.keyboardWillShowNotification, "keyboard comes"),
        (UIResponder.keyboardWillHideNotification, "keyboard goes"),
        (UIApplication.willResignActiveNotification, "app not active"),
    ]

    var body: some View {
        List {
            // Nothing on the page changes before somebody asks: a new page could take a menu away.
            Button("show") { shown = TrialLog.all.lines.joined(separator: "; ") }
            Section("iOS") { SystemText(link: "常見問題", hasBar: false) }
            Section("iOS with a bar") { SystemText(link: "交通方式", hasBar: true) }
            Section("ours") { RichTextEditor("ours", text: $ours) }
            Text(shown).font(.caption2).accessibilityIdentifier("trial-log")
        }
        .onAppear { TrialLog.all.begin() }
        .environment(\.openURL, OpenURLAction { _ in
            TrialLog.all.add("opened")
            return .handled
        })
        .onReceive(Publishers.MergeMany(Self.watched.map { NotificationCenter.default.publisher(for: $0.0) })) { news in
            TrialLog.all.add(Self.watched.first { $0.0 == news.name }?.1 ?? "")
        }
    }

    fileprivate static func text(_ words: String, link: String) -> AttributedString {
        var text = AttributedString(words)
        if let range = text.range(of: link) { text[range].link = URL(string: "https://example.com/questions") }
        return text
    }
}

@MainActor
private final class TrialLog {
    static let all = TrialLog()

    private(set) var lines: [String] = []
    private var start = ProcessInfo.processInfo.systemUptime
    private var layers = ""

    /// The app goes on running when a page opens anew.
    func begin() {
        lines = []
        layers = ""
        start = ProcessInfo.processInfo.systemUptime
    }

    func add(_ what: String) {
        lines.append(String(format: "%.2f ", ProcessInfo.processInfo.systemUptime - start) + what)
    }

    func add(_ what: String, _ touches: Set<UITouch>) {
        let when = touches.first?.timestamp ?? 0
        add(what + String(format: " at %.2f", when - start))
    }

    /// A menu of iOS lies over the page, in the same window or in one of its own.
    func watch(_ window: UIWindow) {
        Task { [weak window] in
            for _ in 0..<200 {
                guard let window else { return }
                let over = (window.windowScene?.windows ?? []).flatMap { [$0 as UIView] + $0.subviews }
                let now = over.map { String(describing: type(of: $0)) }.joined(separator: ",")
                if now != layers {
                    layers = now
                    add("over the page: " + now)
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
}

/// Sees every finger and takes none.
private final class TouchLog: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        TrialLog.all.add("down", touches)
        if let window = view as? UIWindow { TrialLog.all.watch(window) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        TrialLog.all.add("up", touches)
        state = .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        TrialLog.all.add("cancelled", touches)
        state = .failed
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}

private final class TrialTextView: UITextView {
    override func motionBegan(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        TrialLog.all.add("shake begins")
        super.motionBegan(motion, with: event)
    }

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        TrialLog.all.add("shake ends")
        super.motionEnded(motion, with: event)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window, !(window.gestureRecognizers ?? []).contains(where: { $0 is TouchLog }) else { return }
        let log = TouchLog()
        log.cancelsTouchesInView = false
        log.delaysTouchesEnded = false
        window.addGestureRecognizer(log)
    }
}

/// `UITextView` as it is, only the link goes to the log instead of Safari.
private struct SystemText: UIViewRepresentable {
    let link: String
    let hasBar: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> TrialTextView {
        let view = TrialTextView()
        view.isScrollEnabled = false
        let text = LinkTrial.text(link + "在這裡，也可以直接問櫃台。", link: link)
        let shown = NSMutableAttributedString(attributedString: NSAttributedString(text))
        shown.addAttribute(
            .font, value: UIFont.preferredFont(forTextStyle: .body), range: NSRange(location: 0, length: shown.length)
        )
        view.attributedText = shown
        view.accessibilityLabel = hasBar ? "iOS with a bar" : "iOS"
        if hasBar {
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 0, height: 44))
            bar.items = [.flexibleSpace(), UIBarButtonItem(title: "格式", style: .plain, target: nil, action: nil)]
            view.inputAccessoryView = bar
        }
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: TrialTextView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: TrialTextView, context: Context) -> CGSize? {
        uiView.sizeThatFits(CGSize(width: proposal.width ?? 300, height: .greatestFiniteMagnitude))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        func textView(
            _ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction
        ) -> UIAction? {
            TrialLog.all.add("asks what a tap does")
            return UIAction { _ in TrialLog.all.add("opened") }
        }

        func textView(
            _ textView: UITextView, menuConfigurationFor textItem: UITextItem, defaultMenu: UIMenu
        ) -> UITextItem.MenuConfiguration? {
            TrialLog.all.add("asks for the menu")
            return .init(menu: defaultMenu)
        }

        func textView(
            _ textView: UITextView, textItemMenuWillDisplayFor textItem: UITextItem,
            animator: any UIContextMenuInteractionAnimating
        ) {
            TrialLog.all.add("menu comes")
        }

        func textView(
            _ textView: UITextView, textItemMenuWillEndFor textItem: UITextItem,
            animator: any UIContextMenuInteractionAnimating
        ) {
            TrialLog.all.add("menu goes")
        }
    }
}

/// Temporary: a shake with nothing of ours on the page. Each line says what arrived.
struct ShakeTrial: View {
    @State private var words = ""
    @State private var shown = ""

    var body: some View {
        List {
            Button("show") { shown = TrialLog.all.lines.joined(separator: "; ") }
            Button("shake here") {
                let name = CFNotificationName("com.apple.UIKit.SimulatorShake" as CFString)
                CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, nil, nil, true)
            }
            TextField("一行", text: $words)
            Section("iOS") { SystemText(link: "常見問題", hasBar: false) }
            Text(shown).font(.caption2).accessibilityIdentifier("trial-log")
        }
        .onAppear {
            TrialLog.all.begin()
            TrialLog.all.add("asks after a shake: \(UIApplication.shared.applicationSupportsShakeToEdit)")
            TrialLog.all.add("setting: \(UIAccessibility.isShakeToUndoEnabled)")
        }
    }
}
