@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Formatted text in every order in which somebody can write, compose, choose formats, paste, drag and take back. It is
/// the real text view of iOS with its real steps, without the finger and the keyboard.
@MainActor
final class RichTextTests: XCTestCase {
    private static let texts = [
        "", "- 手套\n- 雨衣\n- 鞋子", "器材\n1. 手套\n2. 雨衣\n\n- 帽子",
        "先看**說明**，再看[問題](https://example.com/questions)。\n- 圍巾\n- ", "3. 一\n4. ",
    ].map { text in
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    /// After each act the app has what is there, a marker has its one space, and the cursor is among the words. In the end
    /// everything is taken back step by step and done again. What goes wrong is told with as few acts as still do it.
    func testAnyOrder() throws {
        UIView.setAnimationsEnabled(false)
        let asks = try Editor.whatIOSAsks()
        say("iOS asks by itself: \(asks)")
        var found: [String: String] = [:], runs = 0, acts = 0
        let end = Date(timeIntervalSinceNow: 150)
        for seed in 1...2000 where Date.now < end {
            var numbers = Numbers(seed: UInt64(seed))
            let text = seed % Self.texts.count, count = Int.random(in: 3...14, using: &numbers)
            say("--- \(seed), text \(text)")
            let (done, problem) = try run(text, asks) { editor, number in
                number < count ? Act.next(editor, Self.texts.count, &numbers) : nil
            }
            runs += 1
            acts += done.count
            guard let problem else { continue }
            let kind = String(problem.prefix { $0 != ":" })
            say("!!! \(problem)")
            guard found[kind] == nil else { continue }
            found[kind] = ""
            let fewest = found.count > 12 ? done : try shorten(done, text, asks, kind)
            let last = try run(text, asks) { _, number in number < fewest.count ? fewest[number] : nil }.problem
            let told = "seed \(seed), text \(text), \(fewest): \(last ?? problem)"
            found[kind] = told
            say("FOUND \(told)")
        }
        say("\(runs) runs with \(acts) acts, \(found.count) kinds of problems")
        XCTAssertEqual(found.values.sorted(), [])
    }

    private func shorten(_ acts: [Act], _ text: Int, _ asks: Asks, _ kind: String) throws -> [Act] {
        var acts = acts
        for number in acts.indices.reversed() where acts.count > 1 {
            var fewer = acts
            fewer.remove(at: number)
            let problem = try run(text, asks) { _, place in place < fewer.count ? fewer[place] : nil }.problem
            if problem?.hasPrefix(kind) == true { acts = fewer }
        }
        return acts
    }

    private func run(
        _ text: Int, _ asks: Asks, _ next: (Editor, Int) -> Act?
    ) throws -> (acts: [Act], problem: String?) {
        let editor = try Editor(Self.texts[text], asks, others: Self.texts)
        defer { editor.close() }
        var acts: [Act] = [], seen = [editor.stored]
        if editor.stored != Self.texts[text] { return ([], "It is read in another way: \(editor.stored)") }
        while let act = next(editor, acts.count) {
            acts.append(act)
            say("\(act)")
            let before = editor.stored
            if let problem = editor.perform(act) { return (acts, problem) }
            switch editor.forgotten {
            case .before: seen = [before]
            case .after: seen = []
            case nil: break
            }
            seen.append(editor.stored)
        }
        if editor.isComposing, let problem = editor.perform(.unmark) { return (acts, problem) }
        seen.append(editor.stored)
        say("<<<")
        var back = [editor.state]
        while editor.view.undoManager?.canUndo == true {
            if let problem = editor.perform(.back) { return (acts, "Taken back, " + problem) }
            back.append(editor.state)
            if back.count > 90 { return (acts, "Taking back never ends: \(editor.state)") }
        }
        var left = Array(seen.reversed())[...]
        for state in back {
            guard let place = left.firstIndex(of: state.stored) else {
                return (acts, "Taken back, something is there that never was: \(state), \(back.map(\.words))")
            }
            left = left[place...]
        }
        guard back.last?.stored == seen.first else {
            return (acts, "Not everything is taken back: \(back.map(\.words)) instead of \(seen.first.map(String.init(describing:)) ?? "")")
        }
        say(">>>")
        var again = [editor.state]
        while editor.view.undoManager?.canRedo == true, again.count < 90 {
            if let problem = editor.perform(.again) { return (acts, "Done again, " + problem) }
            again.append(editor.state)
        }
        guard Array(again.prefix(back.count)) == back.reversed() else {
            return (acts, "Done again in another way: \(again.map(\.words)) instead of \(back.reversed().map(\.words))")
        }
        return (acts, nil)
    }

    /// At once: nothing comes after an act that stops the app.
    private func say(_ words: String) {
        FileHandle.standardOutput.write(Data("RICHTEXT \(words.replacing("\n", with: "⏎"))\n".utf8))
    }
}

private enum Act {
    case type(String), mark(String), choose(String), unmark, delete
    case select(Double, Double), cut, copy, paste, put(String), putStyled, putPicture, putNothing
    case bold, italic, underline, strike(Bool), list(UITextFormattingViewController.TextList?)
    case link(String), unlink, drag(Double), other(Int), size, back, again

    @MainActor
    static func next(_ editor: Editor, _ texts: Int, _ numbers: inout Numbers) -> Act {
        func one(_ all: [Act]) -> Act { all.randomElement(using: &numbers) ?? .delete }
        func part() -> Double { Double.random(in: 0...1, using: &numbers) }
        let from = part(), to = Bool.random(using: &numbers) ? from : part(), other = Int.random(in: 0..<texts, using: &numbers)
        let letters = editor.letters
        if !letters.isEmpty, part() < 0.6 {
            return one([.mark(letters + "ㄧ"), .mark(letters + "ˇ"), .choose("你"), .choose("你好"), .unmark, .delete, .delete])
        }
        let formats: [Act] = [
            .bold, .italic, .underline, .strike(true), .strike(false), .list(.disc), .list(.hyphen), .list(.decimal), .list(nil),
            .link(""), .link("說明"), .unlink,
        ]
        let writing: [Act] = [
            .type("a"), .type("手"), .type("手套 "), .type("\n"), .type("\n"), .type("- "), .type("1. "), .type("\n- "), .type("👍🏽"),
            .mark("ㄋ"), .mark("ㄋ"), .mark("ㄋ"), .delete, .delete, .delete,
        ]
        let clipboard: [Act] = [
            .cut, .copy, .paste, .paste, .put("貼"), .put("一\n二"), .put("- 一\n- 二"), .put("1. 一\n"), .put("看\n- "), .putStyled,
            .putPicture, .putNothing,
        ]
        let chance = part()
        if chance < 0.4 { return one(writing) }
        if chance < 0.6 { return .select(from, to) }
        if chance < 0.75 { return one(formats) }
        if chance < 0.88 { return one(clipboard) }
        return one([.drag(from), .drag(to), .other(other), .size, .back, .back, .back, .again, .again])
    }
}

/// The same numbers each time.
private struct Numbers: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var one = state
        one = (one ^ (one >> 30)) &* 0xBF58_476D_1CE4_E5B9
        one = (one ^ (one >> 27)) &* 0x94D0_49BB_1331_11EB
        return one ^ (one >> 31)
    }
}

/// Whether iOS asks the delegate itself when the text is told to do this, or only when a key does it.
private struct Asks {
    var type = false, delete = false, mark = false
}

private final class Asked: NSObject, UITextViewDelegate {
    var count = 0

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        count += 1
        return true
    }
}

@MainActor
@Observable
private final class Page {
    var text: AttributedString
    var size = DynamicTypeSize.large

    init(_ text: AttributedString) { self.text = text }
}

private struct PageView: View {
    @Bindable var page: Page

    var body: some View {
        ScrollView { RichTextEditor("Text", text: $page.text) }
            .dynamicTypeSize(page.size)
    }
}

private struct State: Equatable {
    let stored: AttributedString, words: String
}

/// The editor on a page of an app.
@MainActor
private final class Editor {
    enum Forgotten { case before, after }

    let view: TextView
    /// Whether what was done until now cannot be taken back any more, since this act or from it on.
    private(set) var forgotten: Forgotten?
    private let page: Page, model: RichTextModel, window: UIWindow, asks: Asks, others: [AttributedString]
    private var hasUnderline = false

    init(_ text: AttributedString, _ asks: Asks, others: [AttributedString]) throws {
        let page = Page(text), window = try Self.window(with: UIHostingController(rootView: PageView(page: page)))
        var found: TextView?
        for _ in 0..<300 where found == nil {
            Self.wait()
            window.layoutIfNeeded()
            found = Self.text(in: window)
        }
        let view = try XCTUnwrap(found, "There is no text")
        (self.page, self.window, self.view, self.asks, self.others) = (page, window, view, asks, others)
        model = try XCTUnwrap(view.delegate as? RichTextModel)
        XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
        settle()
    }

    func close() {
        view.resignFirstResponder()
        window.isHidden = true
        window.rootViewController = nil
        Self.wait()
    }

    static func whatIOSAsks() throws -> Asks {
        let page = UIViewController(), window = try window(with: page), view = UITextView(), asked = Asked()
        view.frame = CGRect(x: 0, y: 100, width: 300, height: 300)
        page.view.addSubview(view)
        view.delegate = asked
        XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
        var asks = Asks()
        func isAsked(_ act: () -> Void) -> Bool {
            asked.count = 0
            act()
            wait()
            return asked.count > 0
        }
        asks.type = isAsked { view.insertText("a") }
        asks.delete = isAsked { view.deleteBackward() }
        asks.mark = isAsked { view.setMarkedText("ㄋ", selectedRange: NSRange(location: 1, length: 0)) }
        window.isHidden = true
        return asks
    }

    private static func window(with page: UIViewController) throws -> UIWindow {
        var scene: UIWindowScene?
        for _ in 0..<1000 where scene?.activationState != .foregroundActive {
            wait()
            scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        }
        let window = UIWindow(windowScene: try XCTUnwrap(scene))
        window.rootViewController = page
        window.makeKeyAndVisible()
        return window
    }

    private static func text(in view: UIView) -> TextView? {
        if let found = view as? TextView { return found }
        for one in view.subviews {
            if let found = text(in: one) { return found }
        }
        return nil
    }

    private static func wait() { RunLoop.main.run(until: .now + 0.003) }

    /// iOS closes a step at the end of the event.
    private func settle() {
        Self.wait()
        for _ in 0..<50 where view.undoManager?.groupingLevel != 0 { Self.wait() }
    }

    // MARK: What is there

    var stored: AttributedString { view.stored }
    var state: State { State(stored: view.stored, words: String(view.text.utf16.prefix(view.endOfWords)) ?? "") }
    var isComposing: Bool { view.markedTextRange != nil }
    var letters: String { view.markedTextRange.flatMap { view.text(in: $0) } ?? "" }

    private func words(in place: NSRange) -> String { (view.text as NSString).substring(with: place) }

    private var problem: String? {
        let all = view.textStorage, end = view.endOfWords, whole = NSRange(location: 0, length: all.length)
        var spaces: [NSRange] = [], above: NSTextList?, place = 0
        all.enumerateAttribute(NSAttributedString.Key("isForMarker"), in: whole) { value, range, _ in
            if value != nil { spaces.append(range) }
        }
        let there = "\((all.string as String).debugDescription), cursor \(view.selectedRange), composing \(letters)"
        if page.text != view.stored { return "The app has something else: \(page.text) instead of \(view.stored), \(there)" }
        if !hasUnderline, view.stored.runs.contains(where: { $0.uiKit.underlineStyle != nil }) {
            return "The app gets a line that nobody has chosen: \(view.stored), \(there)"
        }
        guard !isComposing else { return nil }
        if NSMaxRange(view.selectedRange) > end { return "The cursor is behind the words: \(there)" }
        if !spaces.isEmpty, spaces != [NSRange(location: all.length - 1, length: 1)] {
            return "The space for a marker is somewhere else: \(spaces) in \(there)"
        }
        let last = (view.text as NSString).paragraphRange(for: NSRange(location: end, length: 0))
        if view.list(of: last) != nil, spaces.isEmpty { return "The last item has no space for its marker: \(there)" }
        while place < all.length {
            let line = (view.text as NSString).paragraphRange(for: NSRange(location: place, length: 0))
            let list = view.list(of: line)
            if let list, let above, list !== above, list.style == above.style { return "One list is two: \(there)" }
            above = list
            place = NSMaxRange(line)
        }
        return nil
    }

    // MARK: What somebody does

    /// Does it and says what is wrong afterwards.
    func perform(_ act: Act) -> String? {
        forgotten = nil
        var problem: String?
        let exception = exceptionIn {
            self.act(act)
            self.settle()
            problem = self.problem
        }
        guard let exception else { return problem }
        let reason = (exception.reason ?? exception.name.rawValue).replacing(":", with: ";")
        let who = exception.callStackSymbols.prefix(14).map { $0.split(separator: " ").dropFirst(3).prefix(3).joined(separator: " ") }
        return "iOS stops the app, \(reason.prefix(50)): \(reason.prefix(300)), \(who)"
    }

    private func act(_ act: Act) {
        let chosen = view.selectedRange, all = view.textStorage
        switch act {
        case .type(let words):
            for letter in words {
                type(String(letter))
                settle()
            }
        case .mark(let letters): mark(letters)
        case .choose(let words): if isComposing { view.insertText(words) }
        case .unmark: if isComposing { view.unmarkText() }
        case .delete: delete()
        case .select(let from, let to):
            if isComposing { view.unmarkText() }
            let end = Double(view.endOfWords), ends = [Int(from * end), Int(to * end)].sorted()
            let place = NSRange(location: ends[0], length: ends[1] - ends[0])
            view.selectedRange = place.length == 0 && place.location == view.endOfWords
                ? place : (view.text as NSString).rangeOfComposedCharacterSequences(for: place)
        case .cut: if chosen.length > 0 { view.cut(nil) }
        case .copy: if chosen.length > 0 { view.copy(nil) }
        case .paste:
            let before = view.text
            view.paste(nil)
            for _ in 0..<40 where view.text == before { Self.wait() }
        case .put(let words): UIPasteboard.general.string = words
        case .putStyled:
            let looks: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 40), .foregroundColor: UIColor.red]
            let words = NSAttributedString(string: "標題\n• 一\n• 二", attributes: looks)
            let data = try? words.data(
                from: NSRange(location: 0, length: words.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            )
            UIPasteboard.general.setData(data ?? Data(), forPasteboardType: "public.rtf")
        case .putPicture: UIPasteboard.general.image = UIImage(systemName: "star")
        case .putNothing: UIPasteboard.general.items = []
        case .bold: view.toggleBoldface(nil)
        case .italic: view.toggleItalics(nil)
        case .underline:
            hasUnderline = true
            view.toggleUnderline(nil)
        case .strike(let isOn): change(.strikethrough(isOn))
        case .list(let list): model.setList(list, in: view)
        case .link(let name):
            if isComposing { view.unmarkText() }
            var link = LinkDraft(words: view.selectedRange, name: words(in: view.selectedRange))
            link.address = "example.com"
            if !name.isEmpty { link.name = name }
            model.write(link)
        case .unlink:
            var links: [NSRange] = []
            all.enumerateAttribute(.link, in: NSRange(location: 0, length: all.length)) { link, place, _ in
                if link != nil { links.append(place) }
            }
            guard let link = links.first else { return }
            view.write(nil, for: .link, in: link)
            model.textViewDidChange(view)
        case .drag(let to): drag(chosen, to: Int(to * Double(view.endOfWords)))
        case .other(let number):
            guard others[number] != page.text else { return }
            forgotten = .after
            page.text = others[number]
            for _ in 0..<100 where view.stored != others[number] { Self.wait() }
        case .size:
            forgotten = .after
            page.size = page.size == .large ? .accessibility1 : .large
            for _ in 0..<6 { Self.wait() }
        case .back: if view.undoManager?.canUndo == true { view.undoManager?.undo() }
        case .again: if view.undoManager?.canRedo == true { view.undoManager?.redo() }
        }
    }

    private func change(_ value: UITextFormattingViewController.ChangeValue) {
        guard let formats = view.textFormattingConfiguration else { return }
        model.textFormattingViewController(UITextFormattingViewController(configuration: formats), didChangeValue: value)
    }

    private func mayChange(_ place: NSRange, _ words: String) -> Bool {
        model.textView(view, shouldChangeTextIn: place, replacementText: words)
    }

    private func type(_ letter: String) {
        guard asks.type || mayChange(view.selectedRange, letter) else { return }
        view.insertText(letter)
    }

    private func mark(_ letters: String) {
        guard isComposing || asks.mark || mayChange(view.selectedRange, letters) else { return }
        view.setMarkedText(letters, selectedRange: NSRange(location: letters.utf16.count, length: 0))
    }

    private func delete() {
        // The keyboard takes the letters apart that are no character yet.
        guard !isComposing else { return mark(String(letters.dropLast())) }
        let cursor = view.selectedRange
        let gone = cursor.length > 0 || cursor.location == 0
            ? cursor : (view.text as NSString).rangeOfComposedCharacterSequence(at: cursor.location - 1)
        guard asks.delete || mayChange(gone, "") else { return }
        view.deleteBackward()
    }

    /// As iOS 27.3 was seen to do it: it says that words come, asks how they look, moves them without a word, forgets all
    /// steps and says that it is over.
    private func drag(_ from: NSRange, to place: Int) {
        guard !isComposing, from.length > 0, place < from.location || place > NSMaxRange(from),
              let start = view.position(from: view.beginningOfDocument, offset: place), let there = view.textRange(from: start, to: start)
        else { return }
        forgotten = .before
        let drop = Drop(), session = NSObject()
        model.textDroppableView(view, willPerformDrop: unsafeBitCast(drop, to: (any UITextDropRequest).self))
        let words = model.textPasteConfigurationSupporting(
            view, combineItemAttributedStrings: [view.textStorage.attributedSubstring(from: from)], for: there
        )
        view.textStorage.replaceCharacters(in: from, with: "")
        let now = place > from.location ? place - from.length : place
        view.textStorage.insert(words, at: now)
        view.undoManager?.removeAllActions()
        view.selectedRange = NSRange(location: now + words.length, length: 0)
        model.textDroppableView(view, dropSessionDidEnd: unsafeBitCast(session, to: (any UIDropSession).self))
    }
}

/// What is asked about a drop.
private final class Drop: NSObject {
    @objc var isSameView: Bool { true }
}
