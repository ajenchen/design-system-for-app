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

    override func setUp() async throws { UIView.setAnimationsEnabled(false) }

    override func tearDown() async throws { close() }

    /// What somebody does, and what the app has then.
    private static let orders: [(name: String, acts: [Act])] = [
        // However a list begins. Delete ends it, and nothing stays in the text.
        ("dash", [.type("- "), .sees("- "), .marker, .delete, .sees("")]),
        ("bullet", [.type("• "), .sees("• "), .marker, .delete, .sees("")]),
        ("star", [.type("* "), .sees("• "), .delete, .sees("")]),
        ("number", [.type("1. "), .sees("1. "), .marker, .delete, .sees("")]),
        ("below words", [.type("手\n- "), .sees("手\n- "), .marker, .delete, .sees("手"), .delete, .sees("")]),
        ("panel", [
            .list(.disc), .sees("• "), .marker, .list(.hyphen), .sees("- "), .marker, .list(.decimal), .sees("1. "), .marker,
            .type("手套"), .sees("1. 手套"), .list(nil), .sees("手套"),
        ]),
        // Return goes on with a list, and ends it on a line without words.
        ("return", [.type("- 手套\n鞋子\n"), .sees("- 手套\n- 鞋子\n- "), .type("\n最後"), .sees("- 手套\n- 鞋子\n最後")]),
        ("between", [
            .type("01. 手套\n- 鞋子\n雨衣"), .select(5, 5), .type("\n帽子"), .sees("01. 手套\n- 鞋子\n- 帽子\n- 雨衣"),
        ]),
        // A typed marker that comes back is words, and what is done again is a list.
        ("marker back", [.type("- "), .back, .type("手套"), .sees("- 手套"), .select(0, 0), .type("好"), .sees("好- 手套")]),
        ("marker again", [
            .type("1. "), .back, .again, .sees("1. "), .type("手套"), .sees("1. 手套"), .select(0, 0), .type("\n"),
            .sees("1. \n2. 手套"),
        ]),
        // Items lose their last word, the last one and one between others, and an item comes to the line before.
        ("emptied", [
            .type("- 手\n鞋"), .delete, .sees("- 手\n- "), .marker, .type("鞋"), .select(1, 1), .delete, .sees("- \n- 鞋"),
            .type("帽\n"), .sees("- 帽\n- \n- 鞋"), .type("子"), .sees("- 帽\n- 子\n- 鞋"), .select(4, 4), .delete, .sees("- 帽\n- 子鞋"),
            .select(0, 4), .delete, .sees("- "), .marker, .type("衣"), .sees("- 衣"),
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
        // Words without formats: a line with no marker is an item too, as in iOS.
        ("lines pasted into an item", [.type("- 手套\n"), .put("鞋子\n1. 雨衣"), .paste, .sees("- 手套\n- 鞋子\n1. 雨衣")]),
        ("line pasted into an item", [.type("- 手套\n"), .put("- 鞋子"), .paste, .sees("- 手套\n- 鞋子")]),
        ("items pasted into their list", [
            .type("- 手套\n鞋子\n"), .select(0, 5), .copy, .select(6, 6), .paste, .sees("- 手套\n- 鞋子\n- 手套\n- 鞋子"),
        ]),
        ("pasted below a list", [.type("3. 手套\n\n"), .put("3. 手套\n4. 鞋子"), .paste, .sees("3. 手套\n4. 手套\n5. 鞋子")]),
        // A step that is taken back in parts: the app gets only its end.
        ("list pasted", [.put("- 一\n- 二"), .paste, .sees("- 一\n- 二")]),
        ("typed over several lines", [
            .type("器材\n1. 手套\n雨衣\n\n- 帽子"), .select(1, 10), .type("a"), .sees("器a子"), .type("b"),
        ]),
        // The space behind the words of an item is not kept.
        ("line joined and parted", [.type("- 圍巾\n"), .delete, .type("\n- "), .sees("- 圍巾\n- -")]),
        // The app gives another text, or the text gets larger, while somebody writes where its empty last item comes.
        ("another text", [.type("帽子手套"), .other(4), .type("手"), .sees("3. 一\n4. 手")]),
        ("another text and return", [.type("帽子手套"), .other(4), .type("\n"), .sees("3. 一\n")]),
        ("larger", [.type("手\n- "), .size, .type("套"), .sees("手\n- 套")]),
        ("larger with nothing else", [.type("- "), .size, .type("套"), .sees("- 套")]),
        // Letters that are no character yet.
        ("composed", [.type("- "), .mark("ㄋ"), .mark("ㄋˇ"), .choose("你"), .type("好"), .sees("- 你好"), .mark("ㄋ"), .unmark]),
        ("not composed", [.type("手"), .mark("ㄋ"), .mark("ㄋˇ"), .delete, .delete, .sees("手")]),
    ]

    func testListsAreTakenBack() throws {
        for (name, acts) in Self.orders {
            let run = try run(0, acts)
            if let problem = run.problem { XCTFail("\(name): \(problem) | \(run.trace.joined(separator: " | "))") }
        }
    }

    /// After each act the app has what is there, a marker has its one space, and the cursor is among the words. In the end
    /// everything is taken back step by step and done again. What goes wrong is told with as few acts as still do it.
    func testAnyOrderIsTakenBack() throws {
        for seed in 1...120 {
            var numbers = Numbers(seed: UInt64(seed))
            let text = seed % Self.texts.count, count = Int.random(in: 3...14, using: &numbers)
            var run = try run(text) { $1 < count ? Act.next($0, Self.texts.count, &numbers) : nil }
            guard let problem = run.problem else { continue }
            // With fewer acts it may go wrong earlier, and then there are even fewer.
            for number in run.acts.indices.reversed() where run.acts.count > 1 && number < run.acts.count {
                var fewer = run.acts
                fewer.remove(at: number)
                let shorter = try self.run(text, fewer)
                if shorter.problem?.prefix(25) == problem.prefix(25) { run = shorter }
            }
            XCTFail("seed \(seed), \(run.acts): \(run.problem ?? "") | \(run.trace.joined(separator: " | "))")
        }
    }

    /// iOS alone: a letter that comes while others are composed it notes twice, and stops the app when both are taken back.
    /// With the keyboard of iOS that is looked at on a screen. Once this fails, the orders can type while they compose.
    func testLetterTypedWhileComposingStopsIOS() throws {
        let page = UIViewController(), shown = try Shown(page: page), view = UITextView(frame: page.view.bounds)
        defer { shown.close() }
        view.inputView = UIView()
        page.view.addSubview(view)
        XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
        let acts: [() -> Void] = [
            { view.setMarkedText("ㄋ", selectedRange: NSRange(location: 1, length: 0)) }, { view.insertText("a") },
            { view.undoManager?.undo() }, { view.undoManager?.undo() },
        ]
        let reasons = acts.map { act in
            let reason = exceptionIn(act).map { $0.reason ?? $0.name.rawValue }
            // iOS closes a step at the end of the event.
            XCTAssertTrue(reason != nil || Shown.waits { view.undoManager?.groupingLevel == 0 })
            return reason
        }
        XCTAssertEqual(reasons.prefix(3), [nil, nil, nil])
        XCTAssertTrue(reasons[3]?.contains("Out of bounds") == true, reasons[3] ?? "iOS goes on: \(view.text.debugDescription)")
    }

    /// SwiftUI and UIKit each have a line under words. Both are seen, and the one of UIKit is kept.
    func testLineOfSwiftUIIsKept() {
        var text = AttributedString("手套")
        text.swiftUI.underlineStyle = .single
        var kept = AttributedString("手套")
        kept.uiKit.underlineStyle = .single
        for given in [text, kept] { XCTAssertEqual(given.shown(at: .current).stored(over: .preferredFont(forTextStyle: .body)), kept) }
    }

    /// Only the first number of a list counts, and the others go on from it. What iOS draws and what is kept are the same.
    func testNumbersCountFromTheFirst() {
        let shown = AttributedString("3. 手套\n9. 雨衣\n鞋子").shown(at: .current)
        XCTAssertEqual(shown.stored(over: .preferredFont(forTextStyle: .body)), "3. 手套\n4. 雨衣\n鞋子")
    }

    /// While Writing Tools write in an empty text the app has nothing yet, and the prompt does not stand on the words.
    func testPromptGoesForWritingTools() throws {
        let editor = try self.editor ?? Editor(Self.texts)
        self.editor = editor
        editor.begin("")
        let view = editor.view
        XCTAssertFalse(view.prompt.isHidden, "There is no prompt")
        view.delegate?.textViewWritingToolsWillBegin?(view)
        view.textStorage.append(NSAttributedString(string: "手套", attributes: view.typingAttributes))
        view.delegate?.textViewDidChange?(view)
        XCTAssertEqual(editor.page.text, "", "The app gets what nobody has chosen yet")
        XCTAssertTrue(view.prompt.isHidden, "The prompt stands on the words")
        view.delegate?.textViewWritingToolsDidEnd?(view)
        XCTAssertEqual(editor.page.text, "手套")
    }

    /// With Bold Text all words are bolder on the screen, and only those that somebody has made bold are kept as bold.
    func testBoldTextOfThePhoneIsNotKept() throws {
        let sizes = [UILegibilityWeight.regular, .bold].map { weight in
            UITraitCollection {
                $0.preferredContentSizeCategory = .large
                $0.legibilityWeight = weight
            }
        }
        let plain = sizes.map { UIFont.preferredFont(forTextStyle: .body, compatibleWith: $0) }
        XCTAssertGreaterThan(plain[1].weight, plain[0].weight, "Words do not get bolder: \(plain)")
        let looks: [InlinePresentationIntent?] = [nil, .stronglyEmphasized, .emphasized, [.stronglyEmphasized, .emphasized]]
        for (size, plain) in zip(sizes, plain) {
            for look in looks {
                var text = AttributedString("手套 gloves")
                text.inlinePresentationIntent = look
                let shown = text.shown(at: size), fonts = "\(plain), \(plain.with([]).weight) \(plain.with(look ?? []).weight) \(shown)"
                XCTAssertEqual(shown.stored(over: plain), text, fonts)
            }
            XCTAssertGreaterThan(plain.with(.stronglyEmphasized).weight, plain.weight, "Bold words look like the others")
        }
        // The same in the editor, where somebody writes and chooses formats.
        let typed: [Act] = [.boldText, .type("手套a"), .select(0, 3)]
        let ways: [([Act], InlinePresentationIntent?)] = [
            ([], nil), ([.bold], .stronglyEmphasized), ([.bold, .bold], nil), ([.italic], .emphasized), ([.italic, .italic], nil),
            ([.bold, .italic], [.stronglyEmphasized, .emphasized]), ([.bold, .italic, .bold], .emphasized),
        ]
        for (acts, look) in ways {
            let problem = try run(0, typed + acts).problem, kept = editor?.view.stored
            XCTAssertNil(problem, "\(acts)")
            XCTAssertEqual(kept?.runs.map { $0.inlinePresentationIntent }, [look], "\(acts): \(kept.debugDescription)")
        }
    }

    // MARK: Trial, not for the work branch: how iOS makes words bold with Bold Text

    private func say(_ words: String) {
        FileHandle.standardOutput.write(Data("\nBOLD \(words.replacing("\n", with: "/"))\n".utf8))
    }

    /// The simulator has the setting from its own file. If it does not listen to that, it is told here.
    private func wantBoldText() {
        let round = (try? String(contentsOfFile: "/tmp/richtext-round", encoding: .utf8)) ?? ""
        guard round.hasPrefix("on"), !UIAccessibility.isBoldTextEnabled else { return }
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        for name in ["_AXSSetEnhanceTextLegibilityEnabled", "_AXSEnhanceTextLegibilitySetEnabled"] {
            guard let call = dlsym(library, name) else { say("PHONE has no \(name)"); continue }
            unsafeBitCast(call, to: (@convention(c) (UInt8) -> Void).self)(1)
            Shown.wait(1)
            say("PHONE was told by \(name): \(UIAccessibility.isBoldTextEnabled)")
        }
    }

    private func told(_ font: UIFont?) -> String {
        guard let font else { return "none" }
        let traits = font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
        let weight = (traits?[.weight] as? NSNumber)?.doubleValue ?? -9, all = font.fontDescriptor.symbolicTraits
        return "[\(font.fontName) \(font.pointSize) weight \(weight) isBold \(all.contains(.traitBold)) "
            + "isItalic \(all.contains(.traitItalic)) line \(font.lineHeight) leading \(font.leading)]"
    }

    private func told(_ text: NSAttributedString) -> String {
        var parts: [String] = []
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { look, range, _ in
            let words = (text.string as NSString).substring(with: range), original = look[NSAttributedString.Key("NSOriginalFont")] as? UIFont
            parts.append("\(words.debugDescription) \(told(look[.font] as? UIFont)) from \(told(original))")
        }
        return parts.joined(separator: ", ")
    }

    private func changed(_ font: UIFont, _ change: (UIFontDescriptor.SymbolicTraits) -> UIFontDescriptor.SymbolicTraits) -> UIFont? {
        font.fontDescriptor.withSymbolicTraits(change(font.fontDescriptor.symbolicTraits)).map { UIFont(descriptor: $0, size: 0) }
    }

    /// The body font of UIKit for a page with this weight, or for the phone.
    private func body(_ weight: UILegibilityWeight?) -> UIFont {
        UIFont.preferredFont(forTextStyle: .body, compatibleWith: UITraitCollection {
            $0.preferredContentSizeCategory = .large
            if let weight { $0.legibilityWeight = weight }
        })
    }

    func testTrialFonts() throws {
        wantBoldText()
        say("PHONE has Bold Text \(UIAccessibility.isBoldTextEnabled), traits \(UITraitCollection.current.legibilityWeight.rawValue)")
        let weights: [(String, UILegibilityWeight?, LegibilityWeight?)] = [
            ("of the phone", nil, nil), ("regular", .regular, .regular), ("bold", .bold, .bold),
        ]
        for (name, weight, ofPage) in weights {
            let plain = body(weight)
            say("UIKIT \(name), body: \(told(plain))")
            say("UIKIT \(name), body with traitBold: \(told(changed(plain) { $0.union(.traitBold) }))")
            say("UIKIT \(name), body without traitBold: \(told(changed(plain) { $0.subtracting(.traitBold) }))")
            say("UIKIT \(name), body with traitItalic: \(told(changed(plain) { $0.union(.traitItalic) }))")
            say("UIKIT \(name), body with both: \(told(changed(plain) { $0.union([.traitBold, .traitItalic]) }))")
            let heavy = UIFont.systemFont(ofSize: plain.pointSize, weight: .heavy)
            say("UIKIT \(name), ours heavy: \(told(heavy)), italic \(told(changed(heavy) { $0.union([.traitBold, .traitItalic]) }))")
            let found = Found(), shown = try Shown(FontsView(found: found, weight: ofPage))
            _ = Shown.waits { found.context != nil }
            shown.close()
            guard let context = found.context else { say("SWIFTUI \(name): no context"); continue }
            let fonts: [(String, Font)] = [
                ("body", .body), ("bold", .body.bold()), ("italic", .body.italic()), ("bold italic", .body.bold().italic()),
                ("semibold", .body.weight(.semibold)), ("weight bold", .body.weight(.bold)), ("headline", .headline),
            ]
            for (kind, font) in fonts {
                let resolved = font.resolve(in: context)
                say("SWIFTUI \(name), \(kind): \(told(resolved.ctFont as UIFont)) says \(resolved.weight) isBold \(resolved.isBold)")
            }
        }
    }

    /// A text view of iOS alone, with words in the body font that iOS gives for Bold Text.
    func testTrialIOSAlone() throws {
        wantBoldText()
        let weights: [(String, UILegibilityWeight?)] = [("of the phone", nil), ("regular", .regular), ("bold", .bold)]
        for (name, weight) in weights {
            let page = UIViewController(), shown = try Shown(page: page), view = UITextView(frame: page.view.bounds.insetBy(dx: 20, dy: 120))
            defer { shown.close() }
            view.allowsEditingTextAttributes = true
            view.inputView = UIView()
            if let weight { view.traitOverrides.legibilityWeight = weight }
            page.view.addSubview(view)
            view.attributedText = NSAttributedString(string: "手套a", attributes: [.font: body(weight)])
            XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
            let acts: [(String, () -> Void)] = [
                ("shown", {}), ("bold", { view.toggleBoldface(nil) }), ("bold again", { view.toggleBoldface(nil) }),
                ("bold a third time", { view.toggleBoldface(nil) }), ("italic", { view.toggleItalics(nil) }),
            ]
            for (act, does) in acts {
                view.selectedRange = NSRange(location: 0, length: view.textStorage.length)
                does()
                Shown.wait(0.1)
                let fonts = UITextFormattingViewController.FormattingDescriptor(string: view.textStorage, range: view.selectedRange).fonts
                say("ALONE \(name), \(act): \(told(view.textStorage)) | the panel gets \(fonts.map { told($0) })")
                if ["shown", "bold", "bold again"].contains(act) {
                    shootPanel(of: view, on: page, "\(name)-\(act)".replacing(" ", with: "-"))
                }
            }
        }
    }

    /// The panel of iOS for these words, as a picture.
    private func shootPanel(of view: UITextView, on page: UIViewController, _ name: String) {
        let panel = UITextFormattingViewController(configuration: .init(groups: [.group([.component(.fontAttributes, .automatic)])]))
        panel.formattingDescriptor = .init(string: view.textStorage, range: view.selectedRange)
        page.present(panel, animated: false)
        Shown.wait(1.5)
        let wish = "/tmp/richtext-shoot-\(name)"
        try? Data().write(to: URL(filePath: wish))
        _ = Shown.waits(15) { !FileManager.default.fileExists(atPath: wish) }
        page.dismiss(animated: false)
        Shown.wait(0.5)
        view.becomeFirstResponder()
    }

    /// Our editor, when the page and when the phone says it: before, now, and with the fonts of SwiftUI.
    func testTrialEditor() throws {
        wantBoldText()
        defer { RichTextTrial.way = 0 }
        for way in [1, 0, 2] {
            for isPhone in [false, true] {
                close()
                RichTextTrial.way = way
                let editor = try Editor(Self.texts)
                self.editor = editor
                let name = "way \(way), \(isPhone ? "of the phone" : "of the page")"
                for text in [AttributedString(""), Self.texts[3]] {
                    editor.begin(text)
                    if isPhone { editor.page.weight = nil } else { editor.page.weight = .bold }
                    Shown.wait(0.3)
                    say("EDITOR \(name), plain \(told(editor.view.plain))")
                    let acts: [Act] = text == "" ? [
                        .type("手套a"), .select(0, 3), .bold, .bold, .italic, .bold, .back, .back, .again,
                    ] : [.type("a")]
                    for act in acts {
                        let problem = editor.perform(act), kept = editor.view.stored
                        let runs = kept.runs.map { "\(String(kept[$0.range].characters).debugDescription) \($0.inlinePresentationIntent?.rawValue ?? 0)" }
                        say("EDITOR \(name), \(act): kept \(runs), problem \(problem ?? "none") | \(told(editor.view.textStorage))")
                    }
                }
            }
        }
        close()
    }

    private struct Run {
        var acts: [Act] = [], trace: [String] = []
        var problem: String?
    }

    private func run(_ text: Int, _ acts: [Act]) throws -> Run {
        try run(text) { $1 < acts.count ? acts[$1] : nil }
    }

    private func run(_ text: Int, _ next: (Editor, Int) -> Act?) throws -> Run {
        // The same one as long as nothing goes wrong: a new one takes seconds.
        let editor = try self.editor ?? Editor(Self.texts)
        self.editor = editor
        editor.begin(Self.texts[text])
        var run = Run(trace: ["start: \(editor.told)"])
        run.problem = editor.view.stored != Self.texts[text]
            ? "It is read in another way: \(editor.view.stored)" : problem(in: editor, &run, next)
        if run.problem != nil { close() }
        return run
    }

    private func close() {
        editor?.shown.close()
        editor = nil
    }

    private func problem(in editor: Editor, _ run: inout Run, _ next: (Editor, Int) -> Act?) -> String? {
        func perform(_ act: Act, _ run: inout Run) -> String? {
            let problem = editor.perform(act)
            run.trace.append("\(act): \(editor.told)")
            return problem
        }
        var seen = [editor.view.stored]
        while let act = next(editor, run.acts.count) {
            run.acts.append(act)
            let before = editor.view.stored
            if let problem = perform(act, &run) { return problem }
            switch editor.forgotten {
            case .before: seen = [before]
            case .after: seen = []
            case nil: break
            }
            seen += editor.onTheWay + [editor.view.stored]
        }
        if editor.isComposing, let problem = perform(.unmark, &run) { return problem }
        seen.append(editor.view.stored)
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
}

private enum Act {
    case type(String), mark(String), choose(String), unmark, delete
    /// Another word for the last letter in the same event as what is typed behind it, as iOS corrects it.
    case correct(String, String)
    case select(Int, Int), cut, copy, paste, put(String), putStyled, putPicture, putNothing
    case bold, italic, underline, strike(Bool), list(UITextFormattingViewController.TextList?)
    case link(String), unlink, drag(Int), other(Int), size, boldText, back, again
    /// What the app has to have then, and that iOS draws a marker in the last line and nothing behind it.
    case sees(String), marker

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
            .type("a"), .type("手"), .type("手套 "), .type("\n"), .type("\n"), .type("- "), .type("1. "), .type("\n- "), .type("👍🏽"),
            .correct("好", " "), .mark("ㄋ"), .mark("ㄋ"), .mark("ㄋ"), .delete, .delete, .delete,
        ]
        let clipboard: [Act] = [
            .cut, .copy, .paste, .paste, .put("貼"), .put("一\n二"), .put("- 一\n- 二"), .put("1. 一\n"), .put("看\n- "),
            .putStyled, .putPicture, .putNothing,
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
    /// Without one it is that of the phone.
    var weight: LegibilityWeight? = .regular

    init(_ text: AttributedString) { self.text = text }
}

private struct PageView: View {
    @Bindable var page: Page

    var body: some View {
        ScrollView { RichTextEditor("Text", text: $page.text) }
            .dynamicTypeSize(page.size)
            .transformEnvironment(\.legibilityWeight) { if let weight = page.weight { $0 = weight } }
    }
}

@MainActor
private final class Found {
    var context: Font.Context?
}

private struct FontsView: View {
    let found: Found, weight: LegibilityWeight?

    var body: some View {
        ContextView(found: found)
            .transformEnvironment(\.legibilityWeight) { if let weight { $0 = weight } }
            .dynamicTypeSize(.large)
    }
}

private struct ContextView: View {
    let found: Found
    @Environment(\.fontResolutionContext) private var context

    var body: some View {
        Text("手套").onAppear { found.context = context }
    }
}

private struct State: Equatable {
    let stored: AttributedString, words: String
}

/// The editor on a page of an app.
@MainActor
private final class Editor {
    enum Forgotten { case before, after }

    let view: TextView, shown: Shown
    /// Whether what was done until now cannot be taken back any more, since this act or from it on.
    private(set) var forgotten: Forgotten?
    /// What was there between two letters.
    private(set) var onTheWay: [AttributedString] = []
    let page: Page
    private let model: RichTextModel, others: [AttributedString]
    private var hasUnderline = false, hasCopied = false

    init(_ texts: [AttributedString]) throws {
        (page, others) = (Page(texts[0]), texts)
        shown = try Shown(PageView(page: page))
        view = try XCTUnwrap(shown.all(TextView.self).first, "There is no text")
        model = try XCTUnwrap(view.delegate as? RichTextModel)
        // No key is tapped here, and to draw the keyboard takes long.
        (view.inputView, view.formatBar) = (UIView(), nil)
        (view.autocorrectionType, view.spellCheckingType, view.inlinePredictionType) = (.no, .no, .no)
        XCTAssertTrue(view.becomeFirstResponder(), "Nobody can write")
        settle()
    }

    /// As on a page that has just opened with this text.
    func begin(_ text: AttributedString) {
        if isComposing { view.unmarkText() }
        (forgotten, hasUnderline, hasCopied) = (nil, false, false)
        (page.size, page.weight, page.text) = (.large, .regular, text)
        for turn in 0..<50 where turn == 0 || view.stored != text || !hasSize { wait() }
        view.selectedRange = NSRange(location: view.endOfWords, length: 0)
        view.undoManager?.removeAllActions()
        settle()
    }

    private func wait() { Shown.wait(0.003) }

    /// iOS closes a step at the end of the event.
    private func settle() {
        wait()
        for _ in 0..<50 where view.undoManager?.groupingLevel != 0 { wait() }
    }

    // MARK: What is there

    var state: State { State(stored: view.stored, words: String(view.text.utf16.prefix(view.endOfWords)) ?? "") }
    var isComposing: Bool { view.markedTextRange != nil }
    var letters: String { view.markedTextRange.flatMap { view.text(in: $0) } ?? "" }
    private func words(in place: NSRange) -> String { (view.text as NSString).substring(with: place) }
    var told: String { "\((view.text ?? "").debugDescription), cursor \(view.selectedRange), composing \(letters)" }

    private var problem: String? {
        let all = view.textStorage, end = view.endOfWords, whole = NSRange(location: 0, length: all.length)
        var spaces: [NSRange] = [], above: NSTextList?, place = 0
        all.enumerateAttribute(NSAttributedString.Key("isForMarker"), in: whole) { value, range, _ in
            if value != nil { spaces.append(range) }
        }
        let there = told
        if page.text != view.stored { return "The app has something else: \(page.text) instead of \(view.stored), \(there)" }
        if !hasUnderline, view.stored.runs.contains(where: { $0.uiKit.underlineStyle != nil }) {
            return "The app gets a line that nobody has chosen: \(view.stored), \(there)"
        }
        if !hasSize { return "Not everything is as large as the page says: \(there)" }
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

    /// Whether everything is as large as the page says, also what is typed next.
    private var hasSize: Bool {
        let category = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(page.size))
        let size = UIFont.preferredFont(forTextStyle: .body, compatibleWith: category).pointSize
        var has = (view.typingAttributes[.font] as? UIFont)?.pointSize == size
        let all = view.textStorage
        all.enumerateAttribute(.font, in: NSRange(location: 0, length: all.length)) { font, _, _ in
            has = has && (font as? UIFont)?.pointSize == size
        }
        return has
    }

    /// Whether iOS draws a marker in the last line, and behind it the cursor at most.
    private var hasMarker: Bool {
        shown.window.layoutIfNeeded()
        let all = view.bounds.integral, width = Int(all.width), height = Int(all.height), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(bounds: all, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        var grey = [UInt8](repeating: 255, count: width * height)
        let context = CGContext(
            data: &grey, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        )
        guard let picture = picture.cgImage, let context else { return false }
        context.draw(picture, in: all)
        let lines = stride(from: max(0, height - 22) * width, to: height * width, by: width)
        let drawn = (0..<width).filter { x in lines.contains { grey[$0 + x] < 150 } }
        return (drawn.first ?? width) < 30 && (drawn.last ?? width) < 45
    }

    // MARK: What somebody does

    /// Does it and says what is wrong afterwards.
    func perform(_ act: Act) -> String? {
        (forgotten, onTheWay) = (nil, [])
        var problem: String?
        let exception = exceptionIn {
            self.act(act)
            self.settle()
            problem = self.problem
            let has = String(self.view.stored.characters)
            if case .sees(let words) = act, has != words { problem = "It is \(has.debugDescription)" }
            if case .marker = act, !self.hasMarker { problem = "There is no marker" }
        }
        return exception.map { "iOS stops the app: \($0.reason ?? $0.name.rawValue)" } ?? problem
    }

    private func act(_ act: Act) {
        let chosen = view.selectedRange, all = view.textStorage
        switch act {
        case .type(let words):
            // See `testLetterTypedWhileComposingStopsIOS`.
            if isComposing { view.unmarkText() }
            for letter in words {
                let before = written(String(letter))
                type(String(letter))
                settle()
                // A marker that begins a list is words first, and comes back as words.
                if letter == " ", let before, view.textStorage.length < before.length { onTheWay.append(before.stored(over: view.plain)) }
                onTheWay.append(view.stored)
            }
        case .mark(let letters): mark(letters)
        case .choose(let words):
            guard isComposing else { return }
            view.setMarkedText(words, selectedRange: NSRange(location: words.utf16.count, length: 0))
            view.unmarkText()
        case .correct(let words, let next):
            let end = view.endOfWords
            guard !isComposing, end > 0, chosen == NSRange(location: end, length: 0) else { return }
            let last = (view.text as NSString).rangeOfComposedCharacterSequence(at: end - 1)
            guard !self.words(in: last).allSatisfy(\.isWhitespace),
                  let from = view.position(from: view.beginningOfDocument, offset: last.location),
                  let to = view.position(from: from, offset: last.length), let place = view.textRange(from: from, to: to),
                  mayChange(last, words)
            else { return }
            view.replace(place, withText: words)
            onTheWay.append(view.stored)
            type(next)
        case .unmark: if isComposing { view.unmarkText() }
        case .delete: delete()
        case .select(let from, let to):
            if isComposing { view.unmarkText() }
            let end = view.endOfWords, ends = [min(from, end), min(to, end)].sorted()
            let place = NSRange(location: ends[0], length: ends[1] - ends[0]), words = view.text as NSString
            // No character is taken apart. Without length iOS answers with the one behind the place.
            let whole = place.location < words.length ? words.rangeOfComposedCharacterSequences(for: place) : place
            view.selectedRange = NSRange(location: whole.location, length: place.length > 0 ? whole.length : 0)
        case .cut, .copy:
            guard chosen.length > 0 else { return }
            hasCopied = true
            if case .cut = act { view.cut(nil) } else { view.copy(nil) }
        case .paste:
            guard hasCopied else { return }
            let before = view.text, hasWords = UIPasteboard.general.numberOfItems > 0 && !UIPasteboard.general.hasImages
            view.paste(nil)
            // The first time iOS takes a while. Of a picture nothing comes.
            for _ in 0..<(hasWords ? 400 : 40) where view.text == before { wait() }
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
            for _ in 0..<100 where view.stored != others[number] { wait() }
        case .size:
            forgotten = .after
            page.size = page.size == .large ? .accessibility1 : .large
            for _ in 0..<100 where !hasSize { wait() }
        case .boldText:
            forgotten = .after
            page.weight = .bold
            for _ in 0..<100 where !view.plain.isBold { wait() }
        case .back: if view.undoManager?.canUndo == true { view.undoManager?.undo() }
        case .again: if view.undoManager?.canRedo == true { view.undoManager?.redo() }
        case .sees, .marker: break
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

    /// The text with this letter at the cursor, and nothing else.
    private func written(_ letter: String) -> NSAttributedString? {
        guard view.selectedRange.length == 0 else { return nil }
        let all = NSMutableAttributedString(attributedString: view.textStorage)
        all.insert(NSAttributedString(string: letter, attributes: view.typingAttributes), at: view.selectedRange.location)
        return all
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
              let start = view.position(from: view.beginningOfDocument, offset: place),
              let there = view.textRange(from: start, to: start)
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
