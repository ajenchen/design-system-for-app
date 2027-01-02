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

    private var editor: Editor?
    private var times: [String: (count: Int, seconds: Double)] = [:]

    /// What somebody does with lists, and what the app has then.
    private static let orders: [(name: String, acts: [Act])] = [
        // However a list begins. Delete ends it, and nothing stays in the text.
        ("dash", [.type("- "), .sees("- "), .delete, .sees("")]),
        ("bullet", [.type("• "), .sees("• "), .delete, .sees("")]),
        ("star", [.type("* "), .sees("• "), .delete, .sees("")]),
        ("number", [.type("1. "), .sees("1. "), .delete, .sees("")]),
        ("below words", [.type("手\n- "), .sees("手\n- "), .delete, .sees("手"), .delete, .sees("")]),
        ("panel", [
            .list(.disc), .sees("• "), .list(.hyphen), .sees("- "), .list(.decimal), .sees("1. "), .type("手套"), .sees("1. 手套"),
            .list(nil), .sees("手套"),
        ]),
        // Return goes on with a list, and ends it on a line without words.
        ("return", [.type("- 手套\n鞋子\n"), .sees("- 手套\n- 鞋子\n- "), .type("\n最後"), .sees("- 手套\n- 鞋子\n最後")]),
        ("between", [
            .type("01. 手套\n- 鞋子\n雨衣"), .select(5, 5), .type("\n帽子"), .sees("01. 手套\n- 鞋子\n- 帽子\n- 雨衣"),
        ]),
        // A typed marker that comes back is words, and what is done again is a list.
        ("marker back", [.type("- "), .back, .type("手套"), .sees("- 手套"), .select(0, 0), .type("好"), .sees("好- 手套")]),
        ("marker again", [.type("1. "), .back, .again, .sees("1. "), .type("手套"), .sees("1. 手套"), .select(0, 0), .type("\n"), .sees("1. \n2. 手套")]),
        // Items lose their last word, the last one and one between others, and an item comes to the line before.
        ("emptied", [
            .type("- 手\n鞋"), .delete, .sees("- 手\n- "), .type("鞋"), .select(1, 1), .delete, .sees("- \n- 鞋"), .type("帽\n"),
            .sees("- 帽\n- \n- 鞋"), .type("子"), .sees("- 帽\n- 子\n- 鞋"), .select(4, 4), .delete, .sees("- 帽\n- 子鞋"),
            .select(0, 4), .delete, .sees("- "), .type("衣"), .sees("- 衣"),
        ]),
        // Each line stays what it was: the last one, of which nothing is selected, and the one behind a line that is cut. What
        // is cut can be pasted, and words typed over an item are no item.
        ("cut", [
            .type("手套\n雨衣\n"), .select(0, 6), .list(.decimal), .sees("1. 手套\n2. 雨衣\n"), .select(6, 6), .type("\n鞋"),
            .sees("1. 手套\n2. 雨衣\n\n鞋"), .select(3, 6), .cut, .sees("1. 手套\n\n鞋"), .select(5, 5), .paste,
            .sees("1. 手套\n\n鞋雨衣\n"), .type("- 帽"), .sees("1. 手套\n\n鞋雨衣\n- 帽"), .select(7, 9), .type("子\n"),
            .sees("1. 手套\n\n鞋雨衣子\n"),
        ]),
        // The last pasted line is only a marker, for the words behind it.
        ("pasted marker", [
            .type("- "), .back, .type("手\n- "), .back, .sees("- 手\n- "), .select(0, 6), .copy, .select(6, 6), .type("\n鞋"),
            .select(7, 7), .paste, .sees("- 手\n- \n- 手\n- 鞋"),
        ]),
        // In the middle of a line a marker stays as it is written. An item has its own, and numbers go on.
        ("pasted into words", [.type("看看"), .put("3. 規則\n要簽名"), .select(1, 1), .paste, .sees("看3. 規則\n要簽名看")]),
        ("pasted at the start", [.put("3. 規則\n要簽名"), .paste, .sees("3. 規則\n要簽名")]),
        ("pasted into an item", [.type("3. 手套\n"), .put("3. 手套\n4. 鞋子"), .paste, .sees("3. 手套\n4. 手套\n5. 鞋子")]),
        ("pasted below a list", [.type("3. 手套\n\n"), .put("3. 手套\n4. 鞋子"), .paste, .sees("3. 手套\n4. 手套\n5. 鞋子")]),
    ]

    /// Trial: what was found, in each way of ours and in the text view of iOS alone.
    func testAWays() throws {
        UIView.setAnimationsEnabled(false)
        let orders: [(String, Int, [Act])] = [
            ("two items pasted", 0, [.put("- 一\n- 二"), .paste]),
            ("three items pasted below words", 3, [.put("- 一\n- 二\n- 三"), .type("\n"), .paste]),
            ("typed over several lines", 2, [.select(1, 12), .type("a")]),
            ("typed over several lines again", 2, [.type("手"), .select(1, 13), .type("a"), .type("b")]),
            ("a word is corrected", 3, [.type("a"), .correct("好", " "), .correct("好", " ")]),
            ("a word is corrected in the first line", 0, [.type("a"), .correct("好", " ")]),
            ("written in one event", 0, [.write("- 手")]),
            ("ㄋˇ 你, inserted", 0, [.mark("ㄋ"), .mark("ㄋˇ"), .insert("你")]),
            ("ㄋˇ 你, marked", 0, [.mark("ㄋ"), .mark("ㄋˇ"), .choose("你")]),
            ("ㄋˇ 你 behind words, marked", 2, [.type("手"), .mark("ㄋ"), .mark("ㄋˇ"), .choose("你"), .type("好")]),
            ("ㄋˇ 你, marked, in an item", 3, [.mark("ㄋ"), .mark("ㄋˇ"), .choose("你"), .type("好")]),
            ("ㄋˇ 你好, marked, in an item", 3, [.mark("ㄋ"), .choose("你好"), .mark("ㄋ"), .choose("你")]),
            ("ㄋˇ stays", 3, [.mark("ㄋ"), .mark("ㄋˇ"), .unmark]),
            ("ㄋˇ goes", 3, [.mark("ㄋ"), .mark("ㄋˇ"), .delete, .delete]),
        ]
        for (name, text, acts) in orders {
            for way in 0...2 {
                RichTextTrial.way = way
                let run = try run(text, acts)
                say("WAY \(way) \(name): \(run.problem ?? "good")")
                if way == 0 || run.problem != nil {
                    say("OURS \(run.trace.joined(separator: "\nOURS "))\nLOG \(run.log.suffix(90).joined(separator: "\nLOG "))")
                }
            }
            say("PLAIN \(try Plain.trace(of: Self.texts[text], acts).joined(separator: "\nPLAIN "))")
        }
        RichTextTrial.way = Self.way
    }

    private static var way: Int { (Int(ProcessInfo.processInfo.environment["PART"] ?? "") ?? 0) + 1 }

    func testOrders() throws {
        UIView.setAnimationsEnabled(false)
        RichTextTrial.way = Self.way
        for (name, acts) in Self.orders {
            let run = try run(0, acts)
            guard let problem = run.problem else { continue }
            say("FOUND \(name): \(problem)\nOURS \(run.trace.joined(separator: "\nOURS "))")
            say("LOG \(run.log.suffix(90).joined(separator: "\nLOG "))")
            XCTFail("\(name): \(problem)")
        }
    }

    /// After each act the app has what is there, a marker has its one space, and the cursor is among the words. In the end
    /// everything is taken back step by step and done again. What goes wrong is told with as few acts as still do it.
    func testAnyOrder() throws {
        UIView.setAnimationsEnabled(false)
        RichTextTrial.way = Self.way
        var found: [String: String] = [:], runs = 0, acts = 0, before: (text: Int, acts: [Act]) = (0, [])
        let end = Date(timeIntervalSinceNow: 150), part = Int(ProcessInfo.processInfo.environment["PART"] ?? "") ?? 0
        for seed in (1...20000).map({ part * 100_000 + $0 }) where Date.now < end {
            var numbers = Numbers(seed: UInt64(seed))
            let text = seed % Self.texts.count, count = Int.random(in: 3...14, using: &numbers)
            let first = try run(text) { editor, number in number < count ? Act.next(editor, Self.texts.count, &numbers) : nil }
            runs += 1
            acts += first.acts.count
            defer { before = (text, first.acts) }
            guard let problem = first.problem else { continue }
            let kind = String(problem.prefix { $0 != ":" })
            guard found[kind] == nil else { continue }
            let fewest = found.count > 20 ? first.acts : try shorten(first.acts, text, kind)
            let again = try (0..<6).map { number in
                // First as fast as it goes, then as somebody does it.
                Editor.pause = number < 4 ? 0 : 0.15
                return try run(text, fewest)
            }
            Editor.pause = 0
            let fast = again.prefix(4).count { $0.problem != nil }, slow = again.suffix(2).count { $0.problem != nil }
            let last = again.last { $0.problem != nil } ?? first
            // What the run before has left may be needed too.
            let after = fast > 0 ? 0 : try (0..<2).count { _ in
                _ = try run(before.text, before.acts)
                return try run(text, first.acts).problem != nil
            }
            let acts = last.acts.map { "\($0)" }.joined(separator: ", ")
            found[kind] = "seed \(seed), text \(text), \(fast) of 4 at once, \(slow) of 2 with a pause, \(after) of 2 after the run before: [\(acts)]: \(last.problem ?? "")"
            say("FOUND \(found[kind] ?? "")\nOURS \(last.trace.joined(separator: "\nOURS "))")
            say("LOG \(last.log.suffix(90).joined(separator: "\nLOG "))")
            say("PLAIN \(try Plain.trace(of: Self.texts[text], last.acts).joined(separator: "\nPLAIN "))")
        }
        say("\(runs) runs with \(acts) acts, \(found.count) kinds of problems")
        for (act, time) in times.sorted(by: { $0.value.seconds > $1.value.seconds }) {
            say("TIME \(act) \(time.count) times, \(Int(time.seconds * 1000)) ms")
        }
        say("TIME of the acts alone \(Int(Editor.acting * 1000)) ms")
        XCTAssertEqual(found.keys.sorted(), [])
    }

    private func shorten(_ acts: [Act], _ text: Int, _ kind: String) throws -> [Act] {
        var acts = acts
        for number in acts.indices.reversed() where acts.count > 1 {
            var fewer = acts
            fewer.remove(at: number)
            if try run(text, fewer).problem?.hasPrefix(kind) == true { acts = fewer }
        }
        return acts
    }

    private struct Run {
        var acts: [Act] = [], trace: [String] = [], log: [String] = []
        var problem: String?
    }

    private func run(_ text: Int, _ acts: [Act]) throws -> Run {
        try run(text) { _, number in number < acts.count ? acts[number] : nil }
    }

    private func run(_ text: Int, _ next: (Editor, Int) -> Act?) throws -> Run {
        let begin = Date.now
        // The same one as long as nothing goes wrong: a new one takes seconds.
        let editor = try self.editor ?? Editor(Self.texts)
        self.editor = editor
        editor.begin(Self.texts[text])
        count("begin", begin)
        RichTextTrial.lines = []
        var run = Run()
        run.trace = ["start: \(editor.told)"]
        run.problem = editor.stored != Self.texts[text]
            ? "It is read in another way: \(editor.stored)" : problem(in: editor, &run, next)
        run.log = RichTextTrial.lines
        if run.problem != nil {
            editor.close()
            self.editor = nil
        }
        return run
    }

    private func count(_ name: String, _ begin: Date) {
        let time = times[name] ?? (0, 0)
        times[name] = (time.count + 1, time.seconds - begin.timeIntervalSinceNow)
    }

    private func problem(in editor: Editor, _ run: inout Run, _ next: (Editor, Int) -> Act?) -> String? {
        func perform(_ act: Act, _ run: inout Run) -> String? {
            let begin = Date.now
            defer { count(String("\(act)".prefix { $0 != "(" }), begin) }
            // At once: nothing comes after an act that stops the app.
            say("\(run.trace.count) \(act)")
            let problem = editor.perform(act)
            run.trace.append("\(act): \(editor.told)")
            return problem
        }
        var seen = [editor.stored]
        while let act = next(editor, run.acts.count) {
            run.acts.append(act)
            let before = editor.stored
            if let problem = perform(act, &run) { return problem }
            switch editor.forgotten {
            case .before: seen = [before]
            case .after: seen = []
            case nil: break
            }
            seen += editor.onTheWay
            seen.append(editor.stored)
        }
        if editor.isComposing, let problem = perform(.unmark, &run) { return problem }
        seen.append(editor.stored)
        var back = [editor.state]
        while editor.view.undoManager?.canUndo == true {
            if let problem = perform(.back, &run) { return "Taken back, " + problem }
            back.append(editor.state)
            if back.count > 90 { return "Taking back never ends: \(editor.state)" }
        }
        var left = Array(seen.reversed())[...]
        for state in back {
            guard let place = left.firstIndex(of: state.stored) else {
                return "Taken back, something is there that never was: \(state.words.debugDescription)"
            }
            left = left[place...]
        }
        guard back.last?.stored == seen.first else { return "Not everything is taken back: \(back.map(\.words))" }
        var again = [editor.state]
        while editor.view.undoManager?.canRedo == true, again.count < 90 {
            if let problem = perform(.again, &run) { return "Done again, " + problem }
            again.append(editor.state)
        }
        guard Array(again.prefix(back.count)) == back.reversed() else {
            return "Done again in another way: \(again.map(\.words)) instead of \(back.reversed().map(\.words))"
        }
        return nil
    }

    private func say(_ words: String) {
        for line in words.split(separator: "\n") { FileHandle.standardOutput.write(Data("RICHTEXT \(line)\n".utf8)) }
    }
}

private enum Act {
    case type(String), mark(String), choose(String), unmark, delete
    case correct(String, String), write(String), insert(String)
    case select(Int, Int), cut, copy, paste, put(String), putStyled, putPicture, putNothing
    case bold, italic, underline, strike(Bool), list(UITextFormattingViewController.TextList?)
    case link(String), unlink, drag(Int), other(Int), size, back, again
    /// What the app has to have then.
    case sees(String)

    @MainActor
    static func next(_ editor: Editor, _ texts: Int, _ numbers: inout Numbers) -> Act {
        func one(_ all: [Act]) -> Act { all.randomElement(using: &numbers) ?? .delete }
        func part() -> Double { Double.random(in: 0...1, using: &numbers) }
        func place() -> Int { Int.random(in: 0...editor.view.endOfWords, using: &numbers) }
        let from = place(), to = Bool.random(using: &numbers) ? from : place(), other = Int.random(in: 0..<texts, using: &numbers)
        let letters = editor.letters
        if !letters.isEmpty, part() < 0.6 {
            return one([.mark(letters + "ㄧ"), .mark(letters + "ˇ"), .choose("你"), .choose("你好"), .unmark, .delete, .delete])
        }
        let formats: [Act] = [
            .bold, .italic, .underline, .strike(true), .strike(false), .list(.disc), .list(.hyphen), .list(.decimal), .list(nil),
            .link(""), .link("說明"), .unlink,
        ]
        let writing: [Act] = [
            .type("a"), .type("手"), .type("手套 "), .type("\n"), .type("\n"), .type("- "), .type("1. "), .type("\n- "), .type("👍🏽"), .correct("好", " "),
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

private extension Act {
    /// What somebody has copied in another app.
    @MainActor
    func copy() {
        switch self {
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
        default: break
        }
    }
}

/// The same numbers each time.
private struct Numbers: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
        // Otherwise one seed has the numbers of the one before, from the second one on.
        state = next() ^ (seed << 32)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var one = state
        one = (one ^ (one >> 30)) &* 0xBF58_476D_1CE4_E5B9
        one = (one ^ (one >> 27)) &* 0x94D0_49BB_1331_11EB
        return one ^ (one >> 31)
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
    /// What was there between two letters.
    private(set) var onTheWay: [AttributedString] = []
    private let page: Page, model: RichTextModel, window: UIWindow, others: [AttributedString]
    private let groups = Groups()
    private var hasUnderline = false, hasCopied = false, last = Date.now, gap = 0.0

    init(_ texts: [AttributedString]) throws {
        let page = Page(texts[0]), window = try Self.window(with: UIHostingController(rootView: PageView(page: page)))
        var found: TextView?
        for _ in 0..<300 where found == nil {
            Self.wait()
            window.layoutIfNeeded()
            found = Self.text(in: window)
        }
        let view = try XCTUnwrap(found, "There is no text")
        (self.page, self.window, self.view, others) = (page, window, view, texts)
        model = try XCTUnwrap(view.delegate as? RichTextModel)
        groups.look(at: view)
        // No key is tapped here, and to draw the keyboard takes long.
        (view.inputView, view.formatBar) = (UIView(), nil)
        (view.autocorrectionType, view.spellCheckingType, view.inlinePredictionType) = (.no, .no, .no)
        XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
        if let steps = view.undoManager, !Self.isLooking {
            Self.isLooking = true
            onForgetting(steps) { who in
                MainActor.assumeIsolated { RichTextTrial.lines.append("FORGETS \(frames(of: who, 120))") }
            }
        }
        settle()
    }

    private static var isLooking = false

    /// As on a page that has just opened with this text.
    func begin(_ text: AttributedString) {
        if isComposing { view.unmarkText() }
        (forgotten, hasUnderline, hasCopied) = (nil, false, false)
        (page.size, page.text) = (.large, text)
        for turn in 0..<50 where turn == 0 || view.stored != text { Self.wait() }
        view.selectedRange = NSRange(location: view.endOfWords, length: 0)
        view.undoManager?.removeAllActions()
        settle()
        groups.said = ""
    }

    func close() {
        view.resignFirstResponder()
        window.isHidden = true
        window.rootViewController = nil
        Self.wait()
    }

    static func window(with page: UIViewController) throws -> UIWindow {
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

    static func wait() { RunLoop.main.run(until: .now + 0.003) }

    static var acting = 0.0

    /// How long somebody waits between two acts.
    static var pause = 0.0

    /// iOS closes a step at the end of the event.
    private func settle() {
        Self.wait()
        RunLoop.main.run(until: .now + Self.pause)
        for _ in 0..<50 where view.undoManager?.groupingLevel != 0 { Self.wait() }
    }

    /// For the trace of what went wrong.
    var told: String {
        let steps = view.undoManager
        return "\((view.text ?? "").debugDescription) cursor \(view.selectedRange) composing \(isComposing) level \(steps?.groupingLevel ?? -1) "
            + "back \(steps?.canUndo == true) again \(steps?.canRedo == true) undoing \(steps?.isUndoing == true) "
            + "by event \(steps?.groupsByEvent == true) groups \(groups.take()) after \(Int(gap * 1000)) ms"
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
        (forgotten, onTheWay) = (nil, [])
        gap = -last.timeIntervalSinceNow
        defer { last = .now }
        var problem: String?
        let exception = exceptionIn {
            let begin = Date.now
            self.act(act)
            Self.acting -= begin.timeIntervalSinceNow
            self.settle()
            problem = self.problem
            let has = String(view.stored.characters)
            if case .sees(let words) = act, has != words { problem = "It is \(has.debugDescription) instead of \(words.debugDescription)" }
        }
        guard let exception else { return problem }
        let reason = (exception.reason ?? exception.name.rawValue).replacing(":", with: ";")
        return "iOS stops the app, \(reason.prefix(50)): \(reason.prefix(300)), \(frames(of: exception.callStackSymbols, 16))"
    }

    private func act(_ act: Act) {
        let chosen = view.selectedRange, all = view.textStorage
        switch act {
        case .type(let words):
            for letter in words {
                type(String(letter))
                settle()
                onTheWay.append(view.stored)
            }
        case .mark(let letters): mark(letters)
        case .choose(let words):
            guard isComposing else { return }
            view.setMarkedText(words, selectedRange: NSRange(location: words.utf16.count, length: 0))
            view.unmarkText()
        case .insert(let words): view.insertText(words)
        case .write(let words): for letter in words { type(String(letter)) }
        case .correct(let words, let next):
            // As iOS does when a word is wrong: another one is there in the same event as what was typed.
            let end = view.endOfWords
            guard !isComposing, chosen == NSRange(location: end, length: 0), end > 0, !self.words(in: NSRange(location: end - 1, length: 1)).allSatisfy(\.isWhitespace),
                  let from = view.position(from: view.beginningOfDocument, offset: end - 1), let to = view.position(from: from, offset: 1),
                  let place = view.textRange(from: from, to: to), mayChange(NSRange(location: end - 1, length: 1), words)
            else { return }
            view.replace(place, withText: words)
            onTheWay.append(view.stored)
            type(next)
        case .unmark: if isComposing { view.unmarkText() }
        case .delete: delete()
        case .select(let from, let to):
            if isComposing { view.unmarkText() }
            let end = view.endOfWords, ends = [min(from, end), min(to, end)].sorted()
            let place = NSRange(location: ends[0], length: ends[1] - ends[0])
            view.selectedRange = place.length == 0 && place.location == view.endOfWords
                ? place : (view.text as NSString).rangeOfComposedCharacterSequences(for: place)
        case .cut, .copy:
            guard chosen.length > 0 else { return }
            hasCopied = true
            if case .cut = act { view.cut(nil) } else { view.copy(nil) }
        case .paste:
            guard hasCopied else { return }
            let before = view.text
            view.paste(nil)
            for _ in 0..<40 where view.text == before { Self.wait() }
        case .put, .putStyled, .putPicture, .putNothing:
            hasCopied = true
            act.copy()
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
        case .drag(let to): drag(chosen, to: min(to, view.endOfWords))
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
        case .sees: break
        }
    }

    private func change(_ value: UITextFormattingViewController.ChangeValue) {
        guard let formats = view.textFormattingConfiguration else { return }
        model.textFormattingViewController(UITextFormattingViewController(configuration: formats), didChangeValue: value)
    }

    /// A key asks first. What only tells the text to change does not, as seen on iOS 27.3.
    private func mayChange(_ place: NSRange, _ words: String) -> Bool {
        model.textView(view, shouldChangeTextIn: place, replacementText: words)
    }

    private func type(_ letter: String) {
        guard mayChange(view.selectedRange, letter) else { return }
        view.insertText(letter)
    }

    private func mark(_ letters: String) {
        guard isComposing || mayChange(view.selectedRange, letters) else { return }
        view.setMarkedText(letters, selectedRange: NSRange(location: letters.utf16.count, length: 0))
    }

    private func delete() {
        // The keyboard takes the letters apart that are no character yet.
        guard !isComposing else { return mark(String(letters.dropLast())) }
        let cursor = view.selectedRange
        let gone = cursor.length > 0 || cursor.location == 0
            ? cursor : (view.text as NSString).rangeOfComposedCharacterSequence(at: cursor.location - 1)
        guard mayChange(gone, "") else { return }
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

private func frames(of stack: [String], _ count: Int) -> [String] {
    stack.prefix(count).map { String($0.split(separator: " ").dropFirst(3).prefix(2).joined(separator: " ").prefix(90)) }
}

/// What is asked about a drop.
private final class Drop: NSObject {
    @objc var isSameView: Bool { true }
}

/// Which groups of steps begin (+) and end (-), and when something is taken back (<) or done again (>).
@MainActor
private final class Groups: NSObject {
    var said = ""

    func look(at view: UITextView) {
        for (name, act) in [
            (Notification.Name.NSUndoManagerDidOpenUndoGroup, #selector(begins)), (.NSUndoManagerWillCloseUndoGroup, #selector(ends)),
            (.NSUndoManagerWillUndoChange, #selector(goesBack)), (.NSUndoManagerWillRedoChange, #selector(goesOn)),
        ] { NotificationCenter.default.addObserver(self, selector: act, name: name, object: view.undoManager) }
    }

    @objc private func begins() { said += "+" }
    @objc private func ends() { said += "-" }
    @objc private func goesBack() { said += "<" }
    @objc private func goesOn() { said += ">" }

    func take() -> String {
        defer { said = "" }
        return said
    }
}

/// The same acts in a text view of iOS with nothing of ours.
@MainActor
private enum Plain {
    static func trace(of text: AttributedString, _ acts: [Act]) throws -> [String] {
        let page = UIViewController(), window = try Editor.window(with: page), view = UITextView(), groups = Groups()
        view.frame = CGRect(x: 0, y: 100, width: 300, height: 400)
        page.view.addSubview(view)
        view.attributedText = text.shown(at: UITraitCollection(preferredContentSizeCategory: .large))
        view.allowsEditingTextAttributes = true
        view.inputView = UIView()
        groups.look(at: view)
        XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
        defer { window.isHidden = true }
        var trace: [String] = []
        func perform(_ name: String, _ act: () -> Void) -> Bool {
            let exception = exceptionIn {
                act()
                Editor.wait()
                for _ in 0..<50 where view.undoManager?.groupingLevel != 0 { Editor.wait() }
            }
            trace.append("\(name): \((view.text ?? "").debugDescription) cursor \(view.selectedRange) groups \(groups.take()) "
                + (exception?.reason ?? ""))
            return exception == nil
        }
        guard perform("start", {}) else { return trace }
        for act in acts {
            guard perform("\(act)", { if !does(act, in: view) { trace.append("The next one is left out") } }) else { return trace }
        }
        while view.undoManager?.canUndo == true, trace.count < 60 {
            guard perform("back", { view.undoManager?.undo() }) else { return trace }
        }
        while view.undoManager?.canRedo == true, trace.count < 90 {
            guard perform("again", { view.undoManager?.redo() }) else { return trace }
        }
        return trace
    }

    private static func does(_ act: Act, in view: UITextView) -> Bool {
        switch act {
        case .type(let words): view.insertText(words)
        case .mark(let letters): view.setMarkedText(letters, selectedRange: NSRange(location: letters.utf16.count, length: 0))
        case .choose(let words):
            view.setMarkedText(words, selectedRange: NSRange(location: words.utf16.count, length: 0))
            view.unmarkText()
        case .insert(let words): view.insertText(words)
        case .write(let words): for letter in words { view.insertText(String(letter)) }
        case .correct(let words, let next):
            let end = view.textStorage.length
            guard end > 0, let from = view.position(from: view.beginningOfDocument, offset: end - 1),
                  let place = view.textRange(from: from, to: view.endOfDocument)
            else { return false }
            view.replace(place, withText: words)
            view.insertText(next)
        case .unmark: view.unmarkText()
        case .delete:
            if let place = view.markedTextRange, let letters = view.text(in: place) {
                view.setMarkedText(String(letters.dropLast()), selectedRange: NSRange(location: letters.utf16.count - 1, length: 0))
            } else {
                view.deleteBackward()
            }
        case .select(let from, let to):
            let ends = [min(from, view.textStorage.length), min(to, view.textStorage.length)].sorted()
            view.selectedRange = NSRange(location: ends[0], length: ends[1] - ends[0])
        case .cut: view.cut(nil)
        case .copy: view.copy(nil)
        case .paste:
            view.paste(nil)
            for _ in 0..<20 { Editor.wait() }
        case .put, .putStyled, .putPicture, .putNothing: act.copy()
        case .bold: view.toggleBoldface(nil)
        case .italic: view.toggleItalics(nil)
        case .underline: view.toggleUnderline(nil)
        case .back: if view.undoManager?.canUndo == true { view.undoManager?.undo() }
        case .again: if view.undoManager?.canRedo == true { view.undoManager?.redo() }
        case .strike, .list, .link, .unlink, .drag, .other, .size, .sees: return false
        }
        return true
    }
}
