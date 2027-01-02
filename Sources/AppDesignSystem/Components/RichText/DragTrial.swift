import UIKit

/// Trial, not for the work branch: writes down every step of a drag in a text view, and the test prints it.
@MainActor
public final class DragTrial: NSObject, UITextDragDelegate, UITextDropDelegate {
    private static var all: [DragTrial] = []
    private static let start = Date.now

    /// Whether nobody is asked what may be dropped, as without this. The test wrote it before it opened the page.
    private nonisolated let isSilent: Bool
    private weak var view: UITextView?
    private weak var next: (any UITextDropDelegate)?
    private var watched: Set<ObjectIdentifier> = []
    private var last = ""
    private var lastStep = ""

    private init(_ view: UITextView, next: (any UITextDropDelegate)?) {
        isSilent = (try? String(contentsOfFile: "/tmp/drag-trial-flags", encoding: .utf8))?.contains("silent") == true
        self.view = view
        self.next = next
    }

    public static func watch(_ view: UITextView, next: (any UITextDropDelegate)? = nil) {
        // Only where the test of a drag runs: the others keep their time.
        guard FileManager.default.fileExists(atPath: "/tmp/drag-trial-flags") else {
            view.textDropDelegate = next
            return
        }
        let trial = DragTrial(view, next: next)
        all.append(trial)
        view.textDragDelegate = trial
        view.textDropDelegate = trial
        trial.look()
    }

    override public nonisolated func responds(to selector: Selector!) -> Bool {
        if isSilent,
           selector == #selector(UITextDropDelegate.textDroppableView(_:proposalForDrop:)) { return false }
        return super.responds(to: selector)
    }

    // MARK: What changes by itself

    private func look() {
        Task {
            while let view {
                watchGestures(around: view)
                let now = state(of: view)
                if now != last {
                    let hadWords = last.contains("has words true")
                    last = now
                    say("now")
                    if view.selectedRange.length > 0, !hadWords {
                        try? await Task.sleep(for: .milliseconds(300))
                        say("inside: " + inside(view).map { "\(type(of: $0)) \(round($0.convert($0.bounds, to: view)))" }.joined(separator: ", "))
                    }
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func state(of view: UITextView) -> String {
        "selected \(view.selectedRange) of \(view.textStorage.length), has words \(view.selectedRange.length > 0), writes \(view.isFirstResponder), "
            + "at \(round(view.convert(view.bounds, to: nil)))"
    }

    private func round(_ frame: CGRect) -> String {
        "(\(Int(frame.minX)), \(Int(frame.minY)), \(Int(frame.width)), \(Int(frame.height)))"
    }

    private func say(_ what: String) {
        let line = String(format: "%.2f ", Date.now.timeIntervalSince(Self.start)) + what + (view.map { " | " + state(of: $0) } ?? "")
        let file = URL(filePath: "/tmp/drag-trial.log")
        if !FileManager.default.fileExists(atPath: file.path()) { try? Data().write(to: file) }
        guard let handle = try? FileHandle(forWritingTo: file) else { return }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data((line + "\n").utf8))
        try? handle.close()
    }

    /// Only when it is another one than the last.
    private func sayOnce(_ step: String) {
        guard step != lastStep else { return }
        lastStep = step
        say(step)
    }

    // MARK: Fingers

    private func inside(_ view: UIView) -> [UIView] { view.subviews.flatMap { [$0] + inside($0) } }

    private func watchGestures(around view: UITextView) {
        var views = [view] + inside(view), above = view.superview
        while let one = above {
            views.append(one)
            above = one.superview
        }
        for gesture in views.flatMap({ $0.gestureRecognizers ?? [] }) where watched.insert(ObjectIdentifier(gesture)).inserted {
            gesture.addTarget(self, action: #selector(isRecognized))
        }
    }

    /// A gesture without a finger has no place.
    private func number(_ place: CGFloat) -> String { place.isFinite ? "\(Int(place))" : "-" }

    @objc private func isRecognized(_ gesture: UIGestureRecognizer) {
        guard gesture.state != .changed, let view else { return }
        let states = ["possible", "began", "changed", "ended", "cancelled", "failed"], place = gesture.location(in: view)
        let state = states.indices.contains(gesture.state.rawValue) ? states[gesture.state.rawValue] : "?"
        say("gesture \(type(of: gesture)) \(gesture.name ?? "-") \(state) at (\(number(place.x)), \(number(place.y))) in \(gesture.view.map { "\(type(of: $0))" } ?? "-")")
    }

    // MARK: The drag

    public func textDraggableView(
        _ textDraggableView: any UIView & UITextDraggable, willAnimateLiftWith animator: any UIDragAnimating,
        session: any UIDragSession
    ) { say("drag: lifts \(session.items.count)") }

    public func textDraggableView(
        _ textDraggableView: any UIView & UITextDraggable, dragSessionWillBegin session: any UIDragSession
    ) { say("drag: begins") }

    public func textDraggableView(
        _ textDraggableView: any UIView & UITextDraggable, dragSessionDidEnd session: any UIDragSession,
        with operation: UIDropOperation
    ) { say("drag: is over, operation \(operation.rawValue)") }

    // MARK: The drop

    private func place(_ drop: any UITextDropRequest) -> Int {
        view.map { $0.offset(from: $0.beginningOfDocument, to: drop.dropPosition) } ?? -1
    }

    public func textDroppableView(
        _ textDroppableView: any UIView & UITextDroppable, dropSessionDidEnter session: any UIDropSession
    ) { say("drop: enters") }

    public func textDroppableView(
        _ textDroppableView: any UIView & UITextDroppable, dropSessionDidUpdate session: any UIDropSession
    ) {
        guard let view else { return }
        let finger = session.location(in: view)
        sayOnce("drop: finger at (\(Int(finger.x / 10) * 10), \(Int(finger.y / 5) * 5))")
    }

    public func textDroppableView(
        _ textDroppableView: any UIView & UITextDroppable, proposalForDrop drop: any UITextDropRequest
    ) -> UITextDropProposal {
        let proposal = drop.suggestedProposal
        sayOnce("drop: may come at \(place(drop)), operation \(proposal.operation.rawValue), action \(proposal.dropAction.rawValue), same view \(drop.isSameView), fast \(proposal.useFastSameViewOperations)")
        return proposal
    }

    public func textDroppableView(
        _ textDroppableView: any UIView & UITextDroppable, willPerformDrop drop: any UITextDropRequest
    ) {
        say("drop: comes at \(place(drop)), same view \(drop.isSameView)")
        next?.textDroppableView?(textDroppableView, willPerformDrop: drop)
    }

    public func textDroppableView(
        _ textDroppableView: any UIView & UITextDroppable, dropSessionDidExit session: any UIDropSession
    ) { say("drop: leaves") }

    public func textDroppableView(
        _ textDroppableView: any UIView & UITextDroppable, dropSessionDidEnd session: any UIDropSession
    ) {
        say("drop: is over")
        next?.textDroppableView?(textDroppableView, dropSessionDidEnd: session)
    }
}
