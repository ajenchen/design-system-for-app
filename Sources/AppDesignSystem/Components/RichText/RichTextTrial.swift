import UIKit

/// Trial, not for the work branch: what iOS does in a text view, in its order.
@MainActor
public enum RichTextTrial {
    /// What was said, for a test in the same process. Another one reads the file.
    public static var lines: [String] = []
    /// 0 as it was, 1 tells the app once when something was taken back, 2 takes nothing from the app while it is told.
    public static var way = 0
    private static let hasFile = FileManager.default.fileExists(atPath: "/tmp/richtext-way")

    public static func say(_ what: String, in view: UITextView) {
        let line = "\(what) | \(state(of: view))"
        if hasFile { write(line, to: "/tmp/richtext-trial.log") } else { lines.append(line) }
    }

    static func write(_ line: String, to name: String) {
        let file = URL(filePath: name)
        if !FileManager.default.fileExists(atPath: file.path()) { try? Data().write(to: file) }
        guard let handle = try? FileHandle(forWritingTo: file) else { return }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data((line + "\n").utf8))
        try? handle.close()
    }

    /// What iOS notes, and each state that somebody could see.
    public static func watch(_ view: UITextView) {
        let names = ["WillUndoChange", "DidUndoChange", "WillRedoChange", "DidRedoChange", "DidOpenUndoGroup", "WillCloseUndoGroup"]
        for name in names {
            NotificationCenter.default.addObserver(
                view, selector: #selector(UITextView.trialStep), name: Notification.Name("NSUndoManager\(name)Notification"),
                object: nil
            )
        }
    }

    private static func places(of key: NSAttributedString.Key, in all: NSTextStorage) -> [NSRange] {
        var found: [NSRange] = []
        all.enumerateAttribute(key, in: NSRange(location: 0, length: all.length)) { value, words, _ in
            if value != nil { found.append(words) }
        }
        return found
    }

    private static func state(of view: UITextView) -> String {
        let all = view.textStorage, words = all.string as NSString
        let list = { (look: [NSAttributedString.Key: Any]) -> String in
            (look[.paragraphStyle] as? NSParagraphStyle)?.textLists.last?.markerFormat.rawValue ?? "none"
        }
        var lists: [String] = [], place = 0
        while place < all.length {
            lists.append(list(all.attributes(at: place, effectiveRange: nil)))
            place = NSMaxRange(words.paragraphRange(for: NSRange(location: place, length: 0)))
        }
        let steps = view.undoManager, action: String = steps?.undoActionName ?? ""
        let level: Int = steps?.groupingLevel ?? -1
        let isUndoing: Bool = steps?.isUndoing == true, isRedoing: Bool = steps?.isRedoing == true
        let canUndo: Bool = steps?.canUndo == true, canRedo: Bool = steps?.canRedo == true
        let next: String = list(view.typingAttributes), cursor: NSRange = view.selectedRange
        var said: [String] = ["level \(level) undoing \(isUndoing) again \(isRedoing)"]
        said.append("back \(canUndo) \(action) forward \(canRedo)")
        said.append("\(all.length) \(all.string.debugDescription) lists \(lists)")
        let marked: String = view.markedTextRange.flatMap { view.text(in: $0) } ?? "nothing"
        said.append("composing \(marked)")
        said.append("next \(next) cursor \(cursor)")
        said.append("spaces at \(places(of: NSAttributedString.Key("isForMarker"), in: all)) links at \(places(of: .link, in: all))")
        return said.joined(separator: " | ")
    }
}

extension UITextView {
    @objc fileprivate func trialStep(_ step: Notification) {
        guard let steps = step.object as? UndoManager, steps === undoManager else { return }
        RichTextTrial.say(step.name.rawValue.replacingOccurrences(of: "NSUndoManager", with: "iOS: "), in: self)
    }
}

/// The text view of iOS with nothing of ours. It only says what it is told.
public final class RichTextTrialPlain: UITextView, UITextViewDelegate {
    public override func setMarkedText(_ markedText: String?, selectedRange: NSRange) {
        RichTextTrial.say("marks \(markedText.debugDescription) \(selectedRange)", in: self)
        super.setMarkedText(markedText, selectedRange: selectedRange)
        RichTextTrial.say("has marked", in: self)
    }

    public override func unmarkText() {
        RichTextTrial.say("unmarks", in: self)
        super.unmarkText()
        RichTextTrial.say("has unmarked", in: self)
    }

    public override func insertText(_ text: String) {
        RichTextTrial.say("inserts \(text.debugDescription)", in: self)
        super.insertText(text)
        RichTextTrial.say("has inserted", in: self)
    }

    public override func deleteBackward() {
        RichTextTrial.say("deletes", in: self)
        super.deleteBackward()
        RichTextTrial.say("has deleted", in: self)
    }

    public func textView(_ textView: UITextView, shouldChangeTextIn words: NSRange, replacementText typed: String) -> Bool {
        RichTextTrial.say("asks \(words) \(typed.debugDescription)", in: self)
        return true
    }

    public func textViewDidChange(_ textView: UITextView) { RichTextTrial.say("changed", in: self) }
}
