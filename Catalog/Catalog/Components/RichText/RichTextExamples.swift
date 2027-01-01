import AppDesignSystem
import SpecRecorder
import SwiftUI
import UIKit

enum RichTextExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "reading": RichTextReading()
        case "editing": GroupPage(isWriting: false)
        case "writing": GroupPage(isWriting: true)
        case "empty": RichTextEmpty()
        case "long-prompt": LongPrompt()
        case "lists-ios": ListsOfSystem()
        case "lists-swiftui": ListsInSwiftUI()
        case "trial-item": TrialOfSystem(words: "手套", isItem: true)
        case "trial-space": TrialOfSystem(words: "手套 ", isItem: true)
        case "trial-words": TrialOfSystem(words: "手套", isItem: false)
        default: MissingExample(id: id)
        }
    }
}

private enum Texts {
    static let workshop = text("""
        兩個小時做一張**可以帶回家**的小板凳，做法來自 *Little Stools* 這本小書。第一次拿鋸子也沒關係。
        當天的順序
        1. 量尺寸，在松木板上畫線
        2. 用手鋸切成五塊，講師會在旁邊示範怎麼讓鋸子自己走
        3. 組裝、磨邊、上油
        請先準備
        - 不怕弄髒的衣服
        - 包住腳趾的鞋子
        路線和停車看[交通方式](https://example.com/way)。
        """)

    static let rules = text("""
        器材是大家一起用的，借之前請先看完這幾件事。
        - 取件時跟櫃台一起檢查一遍，有刮傷先拍照
        - **逾期一天**，下一次就不能預約同一件
        - 充電的器材請充飽再還，電池放回原來的盒子
        - 弄壞了請直接說，先一起想辦法修，不會馬上要你賠
        [常見問題](https://example.com/questions)在這裡，也可以直接問櫃台。
        """)

    /// Markdown for bold, italic and links. The option keeps the line breaks, and with them the lists.
    private static func text(_ markdown: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: markdown, options: options)) ?? AttributedString(markdown)
    }
}

private struct RichTextReading: View {
    var body: some View {
        List {
            Section("活動說明") {
                RichText(Texts.workshop)
            }
        }
    }
}

/// Everything on this page is written where it stands.
private struct GroupPage: View {
    /// Whether it opens with the cursor in the text.
    let isWriting: Bool

    @State private var name = "器材小組"
    @State private var rules = Texts.rules
    @FocusState private var focus: Field?

    private enum Field { case name, rules }

    var body: some View {
        List {
            Section {
                NameField("小組名稱", text: $name)
                    .font(.title2.bold())
                    .focused($focus, equals: .name)
            }
            Section("借用須知") {
                RichTextEditor("借用須知", text: $rules, prompt: "選填")
                    .focused($focus, equals: .rules)
            }
            Section {
                LabeledContent("負責人", value: "許家禾")
                LabeledContent("櫃台", value: "一樓大廳")
            }
        }
        .toolbar {
            if focus != nil {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", systemImage: "checkmark", role: .confirm) { focus = nil }
                }
            }
        }
        .task { if isWriting { focus = .rules } }
    }
}

private struct LongPrompt: View {
    private static let prompt = "取件時要檢查什麼、逾期會怎樣、弄壞了找誰，一行寫一件事。"

    @State private var plain = ""
    @State private var text = AttributedString()

    var body: some View {
        Form {
            Section("iOS") {
                TextField("iOS", text: $plain, prompt: Text(Self.prompt), axis: .vertical)
                    .accessibilityLabel("iOS")
            }
            Section("借用須知") {
                RichTextEditor("借用須知", text: $text, prompt: Self.prompt)
            }
        }
    }
}

private struct RichTextEmpty: View {
    @State private var text = AttributedString()

    var body: some View {
        Form {
            Section {
                RichTextEditor("借用須知", text: $text)
            } footer: {
                Text("會出現在預約的頁面。")
            }
            if !text.characters.isEmpty {
                Section("存起來的文字") { Text(String(text.characters)) }
            }
        }
    }
}

/// `Texts.workshop` as UIKit draws it: a text view with `NSTextList`, without a distance of ours.
private struct ListsOfSystem: View {
    private static let steps = ["量尺寸，在松木板上畫線", "用手鋸切成五塊，講師會在旁邊示範怎麼讓鋸子自己走", "組裝、磨邊、上油"]
    private static let things = ["不怕弄髒的衣服", "包住腳趾的鞋子"]

    var body: some View {
        List {
            Section("活動說明") {
                TextOfSystem { font in
                    let text = NSMutableAttributedString()
                    text.add("兩個小時做一張可以帶回家的小板凳，做法來自 Little Stools 這本小書。第一次拿鋸子也沒關係。", font: font)
                    text.add("當天的順序", font: font)
                    // As the panel of iOS makes it.
                    let numbers = NSTextList(markerFormat: .init("{decimal}."), options: 0)
                    for step in Self.steps { text.add(step, in: numbers, font: font) }
                    text.add("請先準備", font: font)
                    let dashes = NSTextList(markerFormat: .hyphen, options: 0)
                    for thing in Self.things { text.add(thing, in: dashes, font: font) }
                    text.add("路線和停車看交通方式。", font: font)
                    text.deleteCharacters(in: NSRange(location: text.length - 1, length: 1))
                    text.set(.font, font.with(.traitBold), on: "可以帶回家")
                    text.set(.font, font.with(.traitItalic), on: "Little Stools")
                    text.set(.link, URL(string: "https://example.com/way"), on: "交通方式")
                    return text
                }
            }
        }
    }
}

/// The same list in the two texts of SwiftUI and in that of UIKit.
private struct ListsInSwiftUI: View {
    @State private var text: AttributedString = {
        let text = NSMutableAttributedString()
        text.addThings(font: nil)
        return AttributedString(text)
    }()

    var body: some View {
        List {
            Section("Text") { Text(text) }
            Section("TextEditor") {
                // In a list it is often only one line high. The same text, unseen, makes room for all of its lines.
                Text(text)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hidden()
                    .overlay { TextEditor(text: $text) }
            }
            Section("UITextView") {
                TextOfSystem(isEditable: true) { font in
                    let text = NSMutableAttributedString()
                    text.addThings(font: font)
                    return text
                }
            }
        }
    }
}

private extension NSMutableAttributedString {
    func add(_ line: String, in list: NSTextList? = nil, font: UIFont?) {
        let paragraph = NSMutableParagraphStyle()
        if let list { paragraph.textLists = [list] }
        var look: [NSAttributedString.Key: Any] = [.paragraphStyle: paragraph]
        if let font { look.merge([.font: font, .foregroundColor: UIColor.label]) { $1 } }
        append(NSAttributedString(string: line + "\n", attributes: look))
    }

    func set(_ key: Key, _ value: Any?, on words: String) {
        if let value { addAttribute(key, value: value, range: (string as NSString).range(of: words)) }
    }

    /// So short that one screen has an item in `Text` and in `TextEditor` at the largest text size too.
    func addThings(font: UIFont?) {
        add("請先準備", font: font)
        let dots = NSTextList(markerFormat: .disc, options: 0)
        for thing in ["圍裙", "包住腳趾的鞋子，鞋底要厚，地上常有木屑"] {
            add(thing, in: dots, font: font)
        }
        // Nothing comes behind them.
        deleteCharacters(in: NSRange(location: length - 1, length: 1))
    }
}

private extension UIFont {
    func with(_ trait: UIFontDescriptor.SymbolicTraits) -> UIFont? {
        fontDescriptor.withSymbolicTraits(trait).map { UIFont(descriptor: $0, size: 0) }
    }
}

private struct TextOfSystem: UIViewRepresentable {
    var isEditable = false
    let text: (UIFont) -> NSAttributedString

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = isEditable
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.accessibilityIdentifier = "text"
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let size = UITraitCollection(
            preferredContentSizeCategory: UIContentSizeCategory(context.environment.dynamicTypeSize)
        )
        view.attributedText = text(.preferredFont(forTextStyle: .body, compatibleWith: size))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        proposal.width.map { width in
            let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            return CGSize(width: width, height: size.height)
        }
    }
}

/// Trial, not for the work branch: the text view of iOS with the panel of iOS, and nothing of ours.
private struct TrialOfSystem: View {
    let words: String
    let isItem: Bool

    var body: some View {
        Form { Section("iOS") { TrialText(words: words, isItem: isItem) } }
    }
}

private struct TrialText: UIViewRepresentable {
    let words: String
    let isItem: Bool

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.allowsEditingTextAttributes = true
        view.accessibilityIdentifier = "text"
        view.textFormattingConfiguration = .init(groups: [
            .group([.component(.fontAttributes, .automatic)]), .group([.component(.listStyles, .automatic)])
        ])
        let text = NSMutableAttributedString()
        let list = isItem ? NSTextList(markerFormat: .hyphen, options: 0) : nil
        text.add(words, in: list, font: UIFont.preferredFont(forTextStyle: .body))
        text.deleteCharacters(in: NSRange(location: text.length - 1, length: 1))
        view.attributedText = text
        RichTextTrial.watch(view)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        proposal.width.map { width in
            CGSize(width: width, height: uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
        }
    }
}
