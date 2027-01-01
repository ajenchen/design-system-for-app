import SwiftUI
import UIKit

/// Formatted text in the text view of iOS, which draws the lists. It is as high as its text; what is around it scrolls.
struct RichTextView: UIViewRepresentable {
    let text: AttributedString
    let model: RichTextModel
    /// What VoiceOver calls it. Only what somebody can write in has a name.
    var title: String?
    var prompt: String?
    /// Gives the app what somebody has changed.
    var store: (AttributedString) -> Void = { _ in }

    func makeUIView(context: Context) -> TextView {
        let view = TextView()
        view.prompt.text = prompt
        view.backgroundColor = .clear
        // The row around it has the margins, as around the note of Contacts.
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = false
        view.isEditable = title != nil
        view.accessibilityLabel = title
        view.allowsEditingTextAttributes = view.isEditable
        view.supportsAdaptiveImageGlyph = false
        // The panel of iOS, with what is kept.
        view.textFormattingConfiguration = .init(groups: [
            .group([.component(.fontAttributes, .automatic)]), .group([.component(.listStyles, .automatic)])
        ])
        // The keyboard of an iPad has its own: https://developer.apple.com/documentation/uikit/uitextinputassistantitem
        if view.isEditable, UIDevice.current.userInterfaceIdiom == .phone { view.formatBar = model.formatBar() }
        view.delegate = model
        view.pasteDelegate = model
        if Trial.way == "A" {
            let itself = PastesItself()
            itself.model = model
            model.pastesItself = itself
            view.pasteDelegate = itself
        }
        model.use(view)
        NotificationCenter.default.addObserver(
            view, selector: #selector(TextView.showSoon), name: UIResponder.keyboardDidChangeFrameNotification,
            object: nil
        )
        return view
    }

    func updateUIView(_ view: TextView, context: Context) {
        model.openURL = context.environment.openURL
        model.store = store
        let category = UIContentSizeCategory(context.environment.dynamicTypeSize)
        model.show(text, at: category)
        view.prompt.isHidden = !text.characters.isEmpty
        view.prompt.font = .preferredFont(
            forTextStyle: .body, compatibleWith: UITraitCollection(preferredContentSizeCategory: category)
        )
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: TextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return nil }
        let height = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: height)
    }
}

final class TextView: UITextView {
    // MARK: The prompt

    /// A text view of iOS has none. In one line that is cut off, as in a `TextField` with `axis: .vertical`.
    let prompt: UILabel = {
        let label = UILabel()
        label.textColor = .placeholderText
        return label
    }()

    override func layoutSubviews() {
        super.layoutSubviews()
        if prompt.superview == nil { addSubview(prompt) }
        prompt.frame = CGRect(x: 0, y: 0, width: bounds.width, height: prompt.sizeThatFits(bounds.size).height)
        if bounds.height != height { showSoon() }
        height = bounds.height
    }

    /// A prompt can be a little higher than a line that is written.
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        var fitting = super.sizeThatFits(size)
        if !prompt.isHidden { fitting.height = max(fitting.height, prompt.sizeThatFits(size).height) }
        return fitting
    }

    /// Without text a `TextField` says its prompt. A prompt that is the name is said already.
    override var accessibilityValue: String? {
        get { text.isEmpty && prompt.text != accessibilityLabel ? prompt.text : super.accessibilityValue }
        set { super.accessibilityValue = newValue }
    }

    // MARK: The line that somebody writes

    private var height: CGFloat = 0
    private let sight = UntilStill()

    @objc func showSoon() { sight.look { [weak self] in self?.showCursor() } }

    /// The page follows the text that has grown, or that the keyboard would cover, as with the note of Contacts. A
    /// `List` does not do what `scrollRectToVisible` asks for. Returns what `UntilStill` asks for.
    private func showCursor() -> [CGRect]? {
        guard isFirstResponder, let page = around(UIScrollView.self), let cursor = selectedTextRange?.end,
              !page.isTracking, !page.isDecelerating
        else { return nil }
        guard window?.rootViewController?.transitionCoordinator == nil else { return [] }
        // As far above the keyboard as there. The cursor ends a little below the words.
        let line = convert(caretRect(for: cursor), to: page).insetBy(dx: 0, dy: -3)
        let seen = page.bounds.inset(by: page.adjustedContentInset)
        if line.maxY > seen.maxY {
            page.contentOffset.y += line.maxY - seen.maxY
        } else if line.minY < seen.minY {
            page.contentOffset.y -= seen.minY - line.minY
        }
        return [line, seen]
    }

    // MARK: The panel of the formats

    /// Stands above the keyboard.
    var formatBar: UIView? { didSet { inputAccessoryView = formatBar } }
    private(set) weak var panel: UITextFormattingViewController?
    private var hasPanel = false

    /// The open panel stands where the keyboard was, as when iOS opens it, so that the words stay selected. `nil` gives
    /// the keyboard back.
    func replaceKeyboard(with panel: UITextFormattingViewController?) {
        self.panel = panel
        hasPanel = panel != nil
        inputView = panel == nil ? nil : UIView()
        inputAccessoryView = panel == nil ? formatBar : nil
        reloadInputViews()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // Somebody pulled the panel down.
        if hasPanel, panel?.presentingViewController == nil { replaceKeyboard(with: nil) }
        return super.hitTest(point, with: event)
    }

    // MARK: Undo

    /// iOS takes back what it has done in the text itself. What we write into it is taken back, and done again, in turn
    /// with that.
    func write(_ value: Any?, for key: NSAttributedString.Key, in words: NSRange) {
        let before = textStorage.attributedSubstring(from: words)
        put(value, for: key, in: words)
        if words.length > 0 { offerToTakeBack(key, to: before, in: words) }
    }

    private func put(_ value: Any?, for key: NSAttributedString.Key, in words: NSRange) {
        if let value {
            textStorage.addAttribute(key, value: value, range: words)
        } else {
            textStorage.removeAttribute(key, range: words)
        }
    }

    private func offerToTakeBack(_ key: NSAttributedString.Key, to before: NSAttributedString, in words: NSRange) {
        // An undo manager does not keep its target alive, but it keeps what the closure has.
        undoManager?.registerUndo(withTarget: before) { [weak self, before] _ in
            self?.takeBack(key, to: before, in: words)
        }
    }

    private func takeBack(_ key: NSAttributedString.Key, to before: NSAttributedString, in words: NSRange) {
        // The app may have given another text since.
        guard NSMaxRange(words) <= textStorage.length else { return }
        let now = textStorage.attributedSubstring(from: words)
        guard now.string == before.string else { return }
        offerToTakeBack(key, to: now, in: words)
        before.enumerateAttribute(key, in: NSRange(location: 0, length: before.length)) { value, part, _ in
            put(value, for: key, in: NSRange(location: words.location + part.location, length: part.length))
        }
        // What is typed next looks like these words. The cursor stays on their last line.
        let isWholeLine = before.string.last?.isNewline == true
        selectedRange = NSRange(location: NSMaxRange(words) - (isWholeLine ? 1 : 0), length: 0)
        typingAttributes = textStorage.attributes(at: NSMaxRange(words) - 1, effectiveRange: nil)
        typingAttributes[.link] = nil
        delegate?.textViewDidChange?(self)
    }

    /// A line, where the cursor is in the text then, and how what is typed there looks.
    struct Line {
        let words: NSAttributedString
        let cursor: Int
        let look: [NSAttributedString.Key: Any]
    }

    /// Words of ours in the place of a line are one step: taken back, the line is as it was written.
    func replace(_ old: Line, with new: Line, at place: Int) {
        let words = NSRange(location: place, length: old.words.length)
        // The app may have given another text since.
        guard NSMaxRange(words) <= textStorage.length,
              textStorage.attributedSubstring(from: words).string == old.words.string
        else { return }
        // The keyboard has to know what is in front of the cursor.
        inputDelegate?.textWillChange(self)
        textStorage.replaceCharacters(in: words, with: new.words)
        inputDelegate?.textDidChange(self)
        selectedRange = NSRange(location: new.cursor, length: 0)
        typingAttributes = new.look
        // What iOS has just typed is a step of its own, also when it comes in the same event. Another group has to be open
        // then: iOS makes one for each event only, closes it at the end, and stops the app when there is none.
        if let undoManager, undoManager.groupingLevel == 1, !undoManager.isUndoing, !undoManager.isRedoing {
            undoManager.endUndoGrouping()
            undoManager.beginUndoGrouping()
        }
        undoManager?.registerUndo(withTarget: old.words) { [weak self, old] _ in
            guard let self else { return }
            replace(new, with: old, at: place)
            delegate?.textViewDidChange?(self)
        }
    }

    // MARK: Formats

    // iOS tells its delegate about typed text only, and not when Delete takes the last marker away.

    override func deleteBackward() {
        super.deleteBackward()
        delegate?.textViewDidChange?(self)
    }

    override func toggleBoldface(_ sender: Any?) {
        super.toggleBoldface(sender)
        delegate?.textViewDidChange?(self)
    }

    override func toggleItalics(_ sender: Any?) {
        super.toggleItalics(sender)
        delegate?.textViewDidChange?(self)
    }

    override func toggleUnderline(_ sender: Any?) {
        super.toggleUnderline(sender)
        delegate?.textViewDidChange?(self)
    }
}

/// What happens in the text view: what the app gets, and the links.
@MainActor
@Observable
final class RichTextModel: NSObject {
    /// The link that the sheet asks for.
    var draft: LinkDraft?

    @ObservationIgnored private weak var view: TextView?
    /// Whether the keyboard was there when the sheet for a link or the panel of the formats opened.
    @ObservationIgnored private var goesOn = false
    /// Not while the panel still opens, when iOS may take the keyboard away for a moment.
    @ObservationIgnored private var isPanelOpen = false
    @ObservationIgnored var openURL: OpenURLAction?
    @ObservationIgnored var store: (AttributedString) -> Void = { _ in }

    @ObservationIgnored private var size = UITraitCollection()
    /// What the app has, and what the text view makes of it when nobody changes anything.
    @ObservationIgnored private var text: AttributedString?
    @ObservationIgnored private var start: (given: AttributedString, stored: AttributedString)?
    /// Where a line with a marker is pasted, how it looks in its list, and how much of the text is behind what is pasted.
    @ObservationIgnored private var pasted: (place: Int, style: NSParagraphStyle, rest: Int)?

    @ObservationIgnored fileprivate var pastesItself: PastesItself?

    /// A list throws the view of a row away and makes a new one, which shows nothing yet.
    func use(_ view: TextView) {
        self.view = view
        text = nil
    }

    func show(_ new: AttributedString, at category: UIContentSizeCategory) {
        guard let view, new != text || category != size.preferredContentSizeCategory else { return }
        size = UITraitCollection(preferredContentSizeCategory: category)
        let shown = self.shown(of: new)
        if new != text { start = (new, shown.stored) }
        let isFirst = text == nil, cursor = view.selectedRange.location
        text = new
        pasted = nil
        view.attributedText = shown
        if !isFirst { view.selectedRange = NSRange(location: min(cursor, shown.length), length: 0) }
        if shown.length == 0 {
            view.typingAttributes = AttributedString.look(
                .preferredFont(forTextStyle: .body, compatibleWith: size), .line(of: nil)
            )
        }
    }

    // MARK: Lists

    /// At the end of a text iOS draws a marker only when something stands behind it. Return puts a space there, which goes
    /// with the first word. So does a list that begins in another way.
    private func itemWithoutWords(_ look: [NSAttributedString.Key: Any]) -> NSAttributedString {
        NSAttributedString(string: " ", attributes: look)
    }

    private func shown(of text: AttributedString, after last: NSTextList? = nil) -> NSAttributedString {
        let shown = text.shown(at: size, after: last)
        let lines = text.characters.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let line = lines.last.map { String($0) } ?? ""
        guard let marker = ListMarker.at(startOf: line), marker.length == line.count else { return shown }
        let before = shown.length > 0 ? list(in: shown.attributes(at: shown.length - 1, effectiveRange: nil)) : last
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: size)
        let all = NSMutableAttributedString(attributedString: shown)
        all.append(itemWithoutWords(AttributedString.look(font, .line(of: marker.list(after: before)))))
        return all
    }

    /// Somebody has typed or pasted a marker: from here on the line belongs to a list, as it does when it is opened again.
    private func beginList() {
        let pasted = self.pasted
        self.pasted = nil
        guard let view, view.markedTextRange == nil else { return }
        let words = view.text as NSString
        // Words that somebody drags to another line are gone from where they were.
        guard pasted?.place ?? 0 <= words.length else { return }
        let cursor = pasted.map { NSRange(location: max($0.place, words.length - $0.rest), length: 0) }
            ?? view.selectedRange
        var line = words.paragraphRange(for: pasted.map { NSRange(location: $0.place, length: 0) } ?? cursor)
        // An item without words has a space in front of what is pasted into it.
        var start = pasted?.place ?? line.location
        // iOS puts an empty line in front of what is pasted into the empty last line.
        if pasted != nil, text(in: line) == "\n", NSMaxRange(line) < words.length {
            start = NSMaxRange(line)
            line = line.union(words.paragraphRange(for: NSRange(location: start, length: 0)))
        }
        guard let marker = ListMarker.at(startOf: text(in: NSRange(location: start, length: NSMaxRange(line) - start)))
        else { return }
        let taken = start - line.location + marker.length
        // Further behind, the marker is one that somebody has taken back.
        let isTyped = list(in: view.typingAttributes) == nil
            && cursor == NSRange(location: line.location + taken, length: 0)
        guard isTyped || pasted != nil else { return }
        let style = pasted?.style ?? .line(of: marker.list(after: list(before: line)))
        var look = view.typingAttributes
        // Of several pasted lines the cursor is in the last one.
        if NSMaxRange(words.paragraphRange(for: cursor)) == NSMaxRange(line) { look[.paragraphStyle] = style }
        let item = NSMutableAttributedString(attributedString: view.textStorage.attributedSubstring(from: line))
        item.deleteCharacters(in: NSRange(location: 0, length: taken))
        item.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: item.length))
        if item.length == 0 { item.append(itemWithoutWords(look)) }
        replace(line, with: item, cursor: max(line.location, cursor.location - taken), look: look)
    }

    private func replace(
        _ line: NSRange, with new: NSAttributedString, cursor: Int, look: [NSAttributedString.Key: Any]
    ) {
        guard let view else { return }
        let words = view.textStorage.attributedSubstring(from: line)
        view.replace(
            .init(words: words, cursor: view.selectedRange.location, look: view.typingAttributes),
            with: .init(words: new, cursor: cursor, look: look), at: line.location
        )
    }

    private func list(before lines: NSRange) -> NSTextList? {
        guard let view, lines.location > 0 else { return nil }
        return list(in: view.textStorage.attributes(at: lines.location - 1, effectiveRange: nil))
    }

    private func list(in look: [NSAttributedString.Key: Any]) -> NSTextList? {
        (look[.paragraphStyle] as? NSParagraphStyle)?.textLists.last
    }

    // MARK: Links

    private func link(at words: NSRange) -> LinkDraft? {
        guard let view else { return nil }
        let whole = NSRange(location: 0, length: view.textStorage.length)
        // The cursor directly behind a link is in it, a selection there is not.
        for place in words.length == 0 ? [words.location, words.location - 1] : [words.location]
        where whole.contains(place) {
            var linked = NSRange()
            let url = view.textStorage.attribute(.link, at: place, longestEffectiveRange: &linked, in: whole) as? URL
            if let url { return LinkDraft(words: linked, address: url.absoluteString, name: text(in: linked)) }
        }
        return nil
    }

    private func commands(at words: NSRange) -> [UIMenuElement] {
        guard let link = link(at: words) else {
            return [UIAction(title: word("加入連結", in: "RichText")) { [weak self] _ in
                guard let self else { return }
                ask(for: LinkDraft(words: words, name: text(in: words)))
            }]
        }
        return [
            UIAction(title: word("編輯連結", in: "RichText")) { [weak self] _ in self?.ask(for: link) },
            UIAction(title: word("移除連結", in: "RichText")) { [weak self] _ in
                guard let self, let view else { return }
                view.write(nil, for: .link, in: link.words)
                textViewDidChange(view)
            }
        ]
    }

    private func ask(for link: LinkDraft) {
        goesOn = view?.isFirstResponder == true
        draft = link
    }

    func write(_ link: LinkDraft) {
        guard let view, let url = link.url else { return }
        var words = link.words
        let name = link.name.isEmpty ? link.address : link.name
        if name != text(in: words), let place = view.textRange(words) {
            view.replace(place, withText: name)
            words.length = (name as NSString).length
        }
        view.write(url, for: .link, in: words)
        view.selectedRange = NSRange(location: NSMaxRange(words), length: 0)
        textViewDidChange(view)
    }

    /// The sheet or the panel took the keyboard away from somebody who was writing.
    func goOnWriting() {
        if goesOn { view?.becomeFirstResponder() }
    }

    private func text(in words: NSRange) -> String {
        view.map { ($0.text as NSString).substring(with: words) } ?? ""
    }
}

private extension UITextView {
    func textRange(_ range: NSRange) -> UITextRange? {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length)
        else { return nil }
        return textRange(from: start, to: end)
    }
}

extension RichTextModel: UITextFormattingViewController.Delegate {
    /// A bar of iOS above the keyboard, with the button that opens the panel. The text view brings it along, because a
    /// `.toolbar` for the keyboard does not come when the cursor is set while the page opens.
    func formatBar() -> UIView {
        // It belongs to the keyboard and stays above it: https://developer.apple.com/documentation/uikit/uiresponder/inputaccessoryview
        let bar = UIToolbar()
        let title = word("格式", in: "RichText"), image = UIImage(systemName: "textformat")
        let formats = UIAction(title: title, image: image) { [weak self] _ in self?.showFormats() }
        bar.items = [.flexibleSpace(), UIBarButtonItem(primaryAction: formats)]
        bar.sizeToFit()
        bar.autoresizingMask = .flexibleWidth
        // As far above the keyboard as the search field of iOS.
        let room = UIView(frame: CGRect(x: 0, y: 0, width: bar.frame.width, height: bar.frame.height + 8))
        room.addSubview(bar)
        return room
    }

    /// The panel of iOS for formats. iOS opens it from the menu of a text only, so for a button we open it.
    func showFormats() {
        guard let view, let formats = view.textFormattingConfiguration else { return }
        let panel = UITextFormattingViewController(configuration: formats)
        panel.delegate = self
        panel.formattingDescriptor = descriptor(of: view)
        // Where there is room for it, it is a bubble beside the words.
        let bubble = panel.popoverPresentationController
        bubble?.sourceView = view
        if let start = view.selectedTextRange?.start { bubble?.sourceRect = view.caretRect(for: start) }
        goesOn = view.isFirstResponder
        isPanelOpen = false
        let page = view.controllerAround
        view.replaceKeyboard(with: panel)
        panel.loadViewIfNeeded()
        keepPageBright(below: bubble?.adaptiveSheetPresentationController ?? panel.sheetPresentationController)
        page?.present(panel, animated: true) { [weak self, weak panel] in
            // Only now the panel has said how high it is.
            self?.keepPageBright(below: panel?.activePresentationController as? UISheetPresentationController)
            self?.goOnWriting()
            self?.isPanelOpen = true
        }
    }

    /// As when iOS opens the panel: the page stays bright, and somebody can select other words.
    private func keepPageBright(below sheet: UISheetPresentationController?) {
        sheet?.largestUndimmedDetentIdentifier = sheet?.detents.last?.identifier
    }

    func textFormattingViewController(
        _ panel: UITextFormattingViewController, didChangeValue change: UITextFormattingViewController.ChangeValue
    ) {
        guard let view else { return }
        switch change {
        case .bold: view.toggleBoldface(nil)
        case .italic: view.toggleItalics(nil)
        case .underline: view.toggleUnderline(nil)
        case .strikethrough(let isOn): strike(isOn, in: view)
        case .textList(let list): setList(list, in: view)
        default: return
        }
        panel.formattingDescriptor = descriptor(of: view)
    }

    func textFormattingDidFinish(_ panel: UITextFormattingViewController) {
        view?.replaceKeyboard(with: nil)
        goOnWriting()
    }

    /// The formats of the selected words, or those of what comes next at the cursor.
    private func descriptor(of view: UITextView) -> UITextFormattingViewController.FormattingDescriptor {
        view.selectedRange.length > 0
            ? .init(string: view.textStorage, range: view.selectedRange) : .init(attributes: view.typingAttributes)
    }

    private func strike(_ isOn: Bool, in view: TextView) {
        let line = isOn ? NSUnderlineStyle.single.rawValue : 0
        view.typingAttributes[.strikethroughStyle] = line
        view.write(line, for: .strikethroughStyle, in: view.selectedRange)
        textViewDidChange(view)
    }

    private func setList(_ list: UITextFormattingViewController.TextList?, in view: TextView) {
        let styles: [UITextFormattingViewController.TextList: NSTextList.MarkerFormat] = [
            .disc: .disc, .hyphen: .hyphen, .decimal: .decimal,
        ]
        let lines = (view.text as NSString).paragraphRange(for: view.selectedRange)
        let marker = list.flatMap { styles[$0] }.map { ListMarker(style: $0) }
        let style = NSParagraphStyle.line(of: marker?.list(after: self.list(before: lines)))
        var look = view.typingAttributes
        look[.paragraphStyle] = style
        if marker != nil, lines.length == 0 {
            replace(lines, with: itemWithoutWords(look), cursor: lines.location, look: look)
        } else if marker == nil, text(in: lines) == " " {
            replace(lines, with: NSAttributedString(), cursor: lines.location, look: look)
        } else {
            view.write(style, for: .paragraphStyle, in: lines)
            view.typingAttributes = look
        }
        textViewDidChange(view)
    }
}

extension RichTextModel: UITextViewDelegate {
    func textViewDidChange(_ view: UITextView) {
        // Only what somebody types or pastes begins a list. A marker that an undo brings back stays as it was written.
        let undo = view.undoManager, isStep = undo?.isUndoing == true || undo?.isRedoing == true
        Trial.note(isStep ? "changed by undo" : "changed", view, isPasting: pasted != nil)
        if !isStep, pasted != nil { Trial.look(at: view) }
        if !isStep, pasted != nil, ["B", "F"].contains(Trial.way) {
            Task {
                guard pasted != nil else { return }
                Trial.note("next turn, before the list", view)
                keep(view, beginsList: true)
                Trial.note("next turn, with the list", view)
            }
        } else {
            let isPaste = !isStep && pasted != nil
            let isLonger = view.attributedText.stored.characters.count > text?.characters.count ?? 0
            keep(view, beginsList: !isStep && (isPaste || isLonger))
            guard isPaste else { return }
            Trial.note("with the list at once", view)
            guard Trial.way == "C" else { return }
            let place = view.selectedRange
            Task {
                Trial.note("next turn, before the cursor", view)
                view.selectedRange = place
                Trial.note("next turn, with the cursor", view)
            }
        }
    }

    private func keep(_ view: UITextView, beginsList: Bool) {
        if beginsList { beginList() }
        let stored = view.attributedText.stored
        let new = stored == start?.stored ? start?.given ?? stored : stored
        guard new != text else { return }
        text = new
        store(new)
    }

    /// Somebody taps 「完成」 or goes to another page while the panel is open: it goes too, and no keyboard comes back.
    func textViewDidEndEditing(_ textView: UITextView) {
        guard isPanelOpen, let panel = view?.panel, panel.presentingViewController != nil else { return }
        goesOn = false
        view?.replaceKeyboard(with: nil)
        if !panel.isBeingDismissed { panel.dismiss(animated: true) }
    }

    func textView(_ textView: UITextView, willBeginFormattingWith viewController: UITextFormattingViewController) {
        // iOS keeps what is above the keyboard, and it would stay above the panel.
        (textView as? TextView)?.formatBar?.isHidden = true
    }

    /// The panel of iOS for formats is closed.
    func textView(_ textView: UITextView, didEndFormattingWith viewController: UITextFormattingViewController) {
        textViewDidChange(textView)
        (textView as? TextView)?.formatBar?.isHidden = false
    }

    func textViewDidChangeSelection(_ view: UITextView) {
        Trial.note("cursor", view)
        // What is typed behind a link does not belong to it.
        if let link = link(at: view.selectedRange), NSMaxRange(link.words) == view.selectedRange.location {
            view.typingAttributes[.link] = nil
        }
        if let panel = self.view?.panel { panel.formattingDescriptor = descriptor(of: view) }
    }

    func textView(
        _ textView: UITextView, editMenuForTextInRanges ranges: [NSValue], suggestedActions: [UIMenuElement]
    ) -> UIMenu? {
        guard textView.isEditable else { return nil }
        return UIMenu(children: suggestedActions + commands(at: ranges.first?.rangeValue ?? textView.selectedRange))
    }

    func textView(
        _ textView: UITextView, menuConfigurationFor textItem: UITextItem, defaultMenu: UIMenu
    ) -> UITextItem.MenuConfiguration? {
        guard textView.isEditable, case .link = textItem.content else {
            return .init(menu: defaultMenu)
        }
        return .init(menu: defaultMenu.replacingChildren(defaultMenu.children + commands(at: textItem.range)))
    }

    /// The app may open links itself, as with those of `Text`.
    func textView(
        _ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction
    ) -> UIAction? {
        guard case .link(let url) = textItem.content else { return defaultAction }
        return UIAction { [weak self] _ in self?.openURL?(url) }
    }
}

extension RichTextModel: UITextPasteDelegate {
    /// Of what is pasted only that stays which is kept. A marker in front of it begins a list at the start of a line, as
    /// a typed one does. Otherwise the first line belongs to the line that it comes into, and no written marker is lost.
    func textPasteConfigurationSupporting(
        _ textPasteConfigurationSupporting: any UITextPasteConfigurationSupporting,
        combineItemAttributedStrings itemStrings: [NSAttributedString], for textRange: UITextRange
    ) -> NSAttributedString {
        Trial.note("paste comes", view, isPasting: true)
        let words = combined(itemStrings, for: textRange)
        Trial.note("paste is \(words.string.debugDescription), list later: \(pasted.map { "\($0.place), \($0.rest) behind" } ?? "no")", view)
        return words
    }

    private func combined(_ itemStrings: [NSAttributedString], for textRange: UITextRange) -> NSAttributedString {
        let new = itemStrings.reduce(into: AttributedString()) { $0 += $1.stored }
        guard let view, let style = view.typingAttributes[.paragraphStyle] else { return new.shown(at: size) }
        let before = view.textRange(from: view.beginningOfDocument, to: textRange.start)
        let cursor = before.flatMap { view.text(in: $0) }?.utf16.count ?? 0
        let line = (view.text as NSString).paragraphRange(for: NSRange(location: cursor, length: 0))
        let inFront = text(in: NSRange(location: line.location, length: cursor - line.location))
        let isInList = list(in: view.typingAttributes) != nil
        // iOS puts a space into an item without words.
        let isAtStart = inFront.isEmpty || (isInList && inFront.allSatisfy { $0 == " " })

        let words = NSMutableAttributedString(attributedString: shown(of: new, after: list(before: line)))
        let first = (words.string as NSString).paragraphRange(for: NSRange(location: 0, length: 0))
        let own = first.length > 0 ? words.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle : nil
        words.addAttribute(.paragraphStyle, value: style, range: first)
        guard let own, let marker = ListMarker.at(startOf: String(new.characters.prefix { !$0.isNewline }))
        else { return words }
        // The marker that iOS draws is not one of the words that somebody has copied.
        let isWritten = itemStrings.first { $0.length > 0 }
            .map { list(in: $0.attributes(at: 0, effectiveRange: nil)) == nil } ?? false
        let hasWholeLines = words.string.contains(where: \.isNewline)
        // The line begins its list once it is there: what iOS puts in front of it would be an item without words.
        if isAtStart, hasWholeLines || (isWritten && !isInList) {
            let behind = view.textRange(from: textRange.end, to: view.endOfDocument)
            pasted = (cursor, own, rest: behind.flatMap { view.text(in: $0) }?.utf16.count ?? 0)
        } else if isAtStart || !isWritten {
            return words
        }
        var look = view.typingAttributes
        look[.link] = nil
        // Without words there is only the space for the marker.
        if marker.length == new.characters.count { words.deleteCharacters(in: first) }
        words.insert(NSAttributedString(string: String(new.characters.prefix(marker.length)), attributes: look), at: 0)
        return words
    }

    /// iOS would still move the line as it was pasted when it is in its list.
    func textPasteConfigurationSupporting(
        _ textPasteConfigurationSupporting: any UITextPasteConfigurationSupporting,
        shouldAnimatePasteOf attributedString: NSAttributedString, to textRange: UITextRange
    ) -> Bool {
        let moves = pasted == nil || Trial.way != "F"
        Trial.note("moves: \(moves)", view)
        return moves
    }

    /// Way A: we put it into the text, and tell iOS where it is.
    fileprivate func paste(_ words: NSAttributedString, to textRange: UITextRange) -> UITextRange {
        guard let view else { return textRange }
        Trial.note("way A puts it in", view)
        guard let pasted, let marker = ListMarker.at(startOf: words.string) else {
            (view as any UITextInput).replace?(textRange, withAttributedText: words)
            Trial.note("way A let iOS put it in", view)
            guard let end = view.selectedTextRange?.end else { return textRange }
            return view.textRange(from: textRange.start, to: end) ?? textRange
        }
        self.pasted = nil
        let all = view.text as NSString, taken = all.length - pasted.rest - pasted.place
        let line = all.paragraphRange(for: NSRange(location: pasted.place, length: taken))
        let own = NSMutableAttributedString(attributedString: words)
        own.deleteCharacters(in: NSRange(location: 0, length: marker.length))
        let new = NSMutableAttributedString(attributedString: view.textStorage.attributedSubstring(from: line))
        let place = pasted.place - line.location
        new.replaceCharacters(in: NSRange(location: place, length: taken), with: own)
        let first = (new.string as NSString).paragraphRange(for: NSRange(location: place, length: 0))
        new.addAttribute(.paragraphStyle, value: pasted.style, range: first)
        var look = view.typingAttributes
        let end = place + own.length
        look[.paragraphStyle] = end > 0 ? new.attribute(.paragraphStyle, at: end - 1, effectiveRange: nil) : pasted.style
        if new.length == 0 { new.append(itemWithoutWords(look)) }
        replace(line, with: new, cursor: line.location + end, look: look)
        textViewDidChange(view)
        Trial.note("way A has put it in", view)
        return view.textRange(NSRange(location: pasted.place, length: own.length)) ?? textRange
    }
}

/// Only for the trial. iOS asks another way when its delegate puts the words in, so only way A has this one.
private final class PastesItself: NSObject, UITextPasteDelegate {
    weak var model: RichTextModel?

    func textPasteConfigurationSupporting(
        _ textPasteConfigurationSupporting: any UITextPasteConfigurationSupporting,
        combineItemAttributedStrings itemStrings: [NSAttributedString], for textRange: UITextRange
    ) -> NSAttributedString {
        model?.textPasteConfigurationSupporting(
            textPasteConfigurationSupporting, combineItemAttributedStrings: itemStrings, for: textRange
        ) ?? NSAttributedString()
    }

    func textPasteConfigurationSupporting(
        _ textPasteConfigurationSupporting: any UITextPasteConfigurationSupporting,
        performPasteOf attributedString: NSAttributedString, to textRange: UITextRange
    ) -> UITextRange {
        model?.paste(attributedString, to: textRange) ?? textRange
    }
}

/// Only for the trial: which way a pasted list begins, and what iOS does step by step. The test reads it as the identifier
/// of the text view.
@MainActor
private enum Trial {
    static let given = ProcessInfo.processInfo.environment["PASTE_WAY"]
    static let way = given ?? "F"
    private static let start = Date.now
    private static var lines: [String] = []
    private static var count = 0
    private static var pasting = Date.distantPast

    static func note(_ what: String, _ view: UITextView?, isPasting: Bool = false) {
        guard given != nil, let view else { return }
        if isPasting { pasting = .now }
        count += 1
        let time = String(format: "%.3f", Date.now.timeIntervalSince(start))
        let cursor = view.selectedRange
        let words = view.text.replacing("\n", with: "⏎")
        let text = view.textStorage
        var lists: [String] = [], place = 0
        while place < text.length {
            let line = (text.string as NSString).paragraphRange(for: NSRange(location: place, length: 0))
            lists.append(marker(text.attribute(.paragraphStyle, at: line.location, effectiveRange: nil)))
            place = NSMaxRange(line)
        }
        let next = marker(view.typingAttributes[.paragraphStyle])
        var parts: [String] = [
            "#\(count) \(time) \(what)",
            "cursor \(cursor.location)+\(cursor.length) of \(text.length)",
            "「\(words)」",
            "lines " + lists.joined(separator: " "),
            "next " + next,
            "steps \(view.undoManager?.groupingLevel ?? -1)",
        ]
        if pasting.timeIntervalSinceNow > -1.5 {
            let calls = Thread.callStackSymbols.dropFirst(2).prefix(14).map { (call: String) -> String in
                let words = call.split(separator: " ").dropFirst(3).map { String($0) }
                return words.prefix { $0 != "+" }.joined(separator: " ")
            }
            parts.append("from " + calls.joined(separator: " < "))
        }
        lines.append(parts.joined(separator: " | ").replacing("\n", with: "⏎"))
        lines = Array(lines.suffix(30))
        view.accessibilityIdentifier = lines.joined(separator: "\n")
    }

    /// What iOS does after it has told its delegate.
    static func look(at view: UITextView) {
        guard given != nil else { return }
        Task {
            note("next turn", view)
            for _ in 0..<4 {
                try? await Task.sleep(for: .milliseconds(250))
                note("a quarter of a second later", view)
            }
        }
    }

    private static func marker(_ style: Any?) -> String {
        guard let list = (style as? NSParagraphStyle)?.textLists.last else { return "words" }
        return list.style == .decimal ? "\(list.startingItemNumber)." : list.style == .hyphen ? "-" : "•"
    }
}
