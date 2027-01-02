@testable import AppDesignSystem
import SwiftUI
import TipKit
import XCTest

private struct TrialTip: Tip {
    let id = UUID().uuidString

    var title: Text { Text("只看附近的器材") }
}

/// Trial, not for the work branch: letters that are still composed when a comment is sent, and a tip in the title bar of a
/// window of a test.
@MainActor
final class HostTrial: XCTestCase {
    struct Draft { var text = "" }

    @Observable final class Talk {
        var answered: String?
        var drafts: [String?: Draft] = [:]
    }

    private struct Answering: View {
        @Bindable var talk: Talk

        var body: some View {
            List { Text("鑰匙在東館櫃台。") }
                .replyThread(item: $talk.answered) { _ in Text("還需要帶什麼嗎？") }
                .safeAreaBar(edge: .bottom) {
                    let draft = Binding { [answered = talk.answered] in
                        talk.drafts[answered] ?? Draft()
                    } set: { [answered = talk.answered] in
                        talk.drafts[answered] = $0
                    }
                    CommentComposer(text: draft.text, isReply: talk.answered != nil) {}
                }
        }
    }

    func testLetters() throws {
        for isReply in [true, false] {
            for way in ["send", "back", "ended, then send", "ended, then back"] where isReply || way.hasSuffix("send") {
                for before in [0, 0.7] {
                    let name = "\(isReply ? "reply" : "comment"), \(way), \(before) s"
                    let talk = Talk(), shown = try Shown(Answering(talk: talk))
                    defer { shown.close() }
                    if isReply { talk.answered = "1" } else { shown.all(UITextView.self).first?.becomeFirstResponder() }
                    func field() -> UITextView? { shown.all(UITextView.self).first(where: \.isFirstResponder) }
                    guard Shown.waits(until: { field() != nil }), let view = field() else {
                        print("LETTERS \(name): no field")
                        continue
                    }
                    view.insertText("帶")
                    view.setMarkedText("ㄧㄢ", selectedRange: NSRange(location: 2, length: 0))
                    if before > 0 { Shown.wait(before) }
                    func say(_ when: String) {
                        print("LETTERS \(name), \(when): field \(view.text ?? "none"), composed \(view.markedTextRange != nil), "
                            + "drafts \(talk.drafts.map { "\($0.key ?? "new"): \($0.value.text)" }), same field \(field() === view)")
                    }
                    say("before")
                    if way.hasPrefix("ended") {
                        let isTaken = UIApplication.shared.sendAction(#selector(UITextInput.unmarkText), to: nil, from: nil, for: nil)
                        say("ended \(isTaken)")
                    }
                    if way.hasSuffix("send") { talk.drafts[talk.answered] = nil }
                    talk.answered = nil
                    Shown.wait(0.3)
                    say("after 0.3")
                    Shown.wait(0.7)
                    say("after 1")
                    view.unmarkText()
                    Shown.wait(0.5)
                    say("after the keyboard has ended them")
                    view.insertText("好")
                    Shown.wait(0.5)
                    say("one more letter")
                }
            }
        }
    }

    func testTips() throws {
        try Tips.configure([.displayFrequency(.immediate)])
        let image = Image(systemName: "mappin.and.ellipse"), name = Text("選取件地點")
        try say("image") { Button {} label: { image }.accessibilityLabel(name).popoverTip($0) }
        try say("in the page", inBar: false) { Button("選取件地點") {}.popoverTip($0) }
        try say("button") { Button("選取件地點", systemImage: "mappin.and.ellipse") {}.popoverTip($0) }
        try say("image again") { Button {} label: { image }.accessibilityLabel(name).popoverTip($0) }
        Tips.showAllTipsForTesting()
        try say("image, all for testing") { Button {} label: { image }.accessibilityLabel(name).popoverTip($0) }
        try say("button, all for testing") { Button("選取件地點", systemImage: "mappin.and.ellipse") {}.popoverTip($0) }
    }

    private func say(_ way: String, inBar: Bool = true, on control: (TrialTip) -> some View) throws {
        let tip = TrialTip(), button = control(tip)
        let shown = try Shown(NavigationStack {
            if inBar {
                Color.clear.toolbar { ToolbarItem(placement: .topBarTrailing) { button } }
            } else {
                button
            }
        })
        defer {
            tip.invalidate(reason: .tipClosed)
            shown.close()
        }
        for second in 0..<12 {
            let windows = shown.window.windowScene?.windows ?? []
            print("TIPTRIAL \(way), \(second) s: \(tip.status), display \(tip.shouldDisplay), key \(shown.window.isKeyWindow), "
                + windows.map { "\(type(of: $0)) \($0.isHidden ? "hidden" : "") \(pages($0.rootViewController))" }.joined(separator: " | "))
            Shown.wait(1)
        }
    }

    private func pages(_ page: UIViewController?) -> String {
        guard let page else { return "none" }
        let children = page.children.map { pages($0) }.joined(separator: ", ")
        let front = page.presentedViewController.map { " IN FRONT \(type(of: $0))" } ?? ""
        return String("\(type(of: page))".prefix(28)) + front + (children.isEmpty ? "" : " (\(children))")
    }
}
