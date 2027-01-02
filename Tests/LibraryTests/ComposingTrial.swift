@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Temporary: where letters go that are still composed when the field is asked to show another text.
@MainActor
final class ComposingTrial: XCTestCase {
    @Observable
    final class Talk {
        var answered: String?
        var drafts: [String?: String] = [:]
        var writes: [String] = []

        func write(_ text: String, for thread: String?) {
            drafts[thread] = text
            writes.append("\(thread ?? "all"):\(text)")
        }
    }

    private struct Answering: View {
        @Bindable var talk: Talk
        /// Whether the thread is looked up when iOS writes, as before the correction.
        let isLate: Bool

        var body: some View {
            List { Text("鑰匙在東館櫃台。") }
                .replyThread(item: $talk.answered) { _ in Text("還需要帶什麼嗎？") }
                .safeAreaBar(edge: .bottom) {
                    CommentComposer(text: isLate ? late : own, isReply: talk.answered != nil) {}
                }
        }

        private var late: Binding<String> {
            Binding { talk.drafts[talk.answered] ?? "" } set: { talk.write($0, for: talk.answered) }
        }

        private var own: Binding<String> {
            Binding { [answered = talk.answered] in
                talk.drafts[answered] ?? ""
            } set: { [answered = talk.answered] in
                talk.write($0, for: answered)
            }
        }
    }

    func testWhereComposedLettersGo() throws {
        for (isLate, endsFirst, sends) in [
            (true, false, false), (false, false, false), (false, true, false),
            (true, false, true), (false, false, true), (false, true, true),
        ] {
            let talk = Talk(), shown = try Shown(Answering(talk: talk, isLate: isLate))
            defer { shown.close() }
            let name = "COMPOSING \(isLate ? "late" : "own")\(endsFirst ? ", ended first" : ""), \(sends ? "sent" : "left")"
            talk.answered = "1"
            _ = Shown.waits { shown.all(UITextView.self).contains(where: \.isFirstResponder) }
            let view = try XCTUnwrap(shown.all(UITextView.self).first(where: \.isFirstResponder), name)
            func tell(_ when: String) {
                Shown.wait(0.5)
                let isSame = shown.all(UITextView.self).contains { $0 === view }
                print("\(name), \(when): drafts \(talk.drafts), field '\(view.text ?? "")', composed \(view.markedTextRange != nil), same field \(isSame), writes \(talk.writes)")
                talk.writes = []
            }
            view.insertText("帶")
            view.setMarkedText("ㄧㄢ", selectedRange: NSRange(location: 2, length: 0))
            tell("composing")
            if endsFirst {
                let isTaken = UIApplication.shared.sendAction(#selector(UITextInput.unmarkText), to: nil, from: nil, for: nil)
                print("\(name): somebody took unmarkText \(isTaken)")
            }
            if sends { talk.drafts[talk.answered] = nil }
            talk.answered = nil
            tell("after it")
            view.unmarkText()
            tell("the keyboard ended them")
            view.insertText("好")
            tell("one more word")
        }
    }

    /// The same for a new comment that is sent while letters are composed: only the text goes away.
    func testWhereComposedLettersGoWhenANewCommentIsSent() throws {
        for endsFirst in [false, true] {
            let talk = Talk(), shown = try Shown(Answering(talk: talk, isLate: false))
            defer { shown.close() }
            let view = try XCTUnwrap(shown.all(UITextView.self).first)
            XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
            view.insertText("帶")
            view.setMarkedText("ㄧㄢ", selectedRange: NSRange(location: 2, length: 0))
            Shown.wait(0.5)
            print("COMPOSING new\(endsFirst ? ", ended first" : ""): drafts \(talk.drafts), writes \(talk.writes)")
            if endsFirst { view.unmarkText() }
            talk.drafts[nil] = nil
            talk.writes = []
            Shown.wait(0.5)
            print("COMPOSING new, sent: drafts \(talk.drafts), field '\(view.text ?? "")', composed \(view.markedTextRange != nil), writes \(talk.writes)")
            view.unmarkText()
            Shown.wait(0.5)
            print("COMPOSING new, the keyboard ended them: drafts \(talk.drafts), field '\(view.text ?? "")', writes \(talk.writes)")
        }
    }
}
