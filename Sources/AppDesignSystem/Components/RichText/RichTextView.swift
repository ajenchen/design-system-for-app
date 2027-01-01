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
        if RichTextTrial.readFlags().contains("tall") { view.textContainerInset.bottom = 60 }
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
        view.textDropDelegate = model
        model.use(view)
        NotificationCenter.default.addObserver(
            view, selector: #selector(TextView.showSoon), name: UIResponder.keyboardDidChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            view, selector: #selector(TextView.stepBegins), name: .NSUndoManagerDidOpenUndoGroup, object: nil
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
        get { !prompt.isHidden && prompt.text != accessibilityLabel ? prompt.text : super.accessibilityValue }
        set { super.accessibilityValue = newValue }
    }

    // MARK: The line that somebody writes

    private var height: CGFloat = 0
    private let sight = UntilStill()
    /// Where the page was when somebody began to write, moved the cursor or scrolled, counted from its top.
    private var home: (cursor: NSRange, place: CGFloat)?

    @discardableResult
    override func becomeFirstResponder() -> Bool {
        if !isFirstResponder, let page = around(UIScrollView.self) {
            home = (selectedRange, page.contentOffset.y + page.adjustedContentInset.top)
            page.panGestureRecognizer.addTarget(self, action: #selector(somebodyScrolls))
        }
        return super.becomeFirstResponder()
    }

    @objc private func somebodyScrolls() { home = nil }

    @objc func showSoon() { sight.look { [weak self] in self?.showCursor() } }

    /// The page follows the text that has grown, or that the keyboard would cover, as with the note of Contacts. A
    /// `List` does not do what `scrollRectToVisible` asks for. Returns what `UntilStill` asks for.
    private func showCursor() -> [CGRect]? {
        guard isFirstResponder, let page = around(UIScrollView.self), let cursor = selectedTextRange?.end,
              !page.isTracking, !page.isDecelerating
        else { return nil }
        // When the keyboard comes, iOS sometimes scrolls to the cursor first. It moves the page on from wherever it is, so
        // a page that this moved meanwhile went up to twice as far.
        guard window?.rootViewController?.transitionCoordinator == nil, !page.isScrollAnimating else { return [] }
        page.layoutIfNeeded()
        // As far above the keyboard as there. The cursor ends a little below the words.
        let line = convert(caretRect(for: cursor), to: page).insetBy(dx: 0, dy: -3)
        let seen = page.bounds.inset(by: page.adjustedContentInset), place = page.contentOffset.y
        // While the keyboard comes, the text may be a line longer for a moment and the keyboard higher. Counted from where
        // the page was, it goes no further than it has to in the end, whoever scrolled before.
        if home?.cursor != selectedRange { home = (selectedRange, place + page.adjustedContentInset.top) }
        let from = (home?.place ?? 0) - page.adjustedContentInset.top
        let to = max(place + line.maxY - seen.maxY, min(from, place + line.minY - seen.minY))
        if to != place { page.contentOffset.y = to }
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

    // MARK: The space for a marker

    private static let isForMarker = NSAttributedString.Key("isForMarker")

    /// Where the words end: in front of the space for a marker, when there is one.
    var endOfWords: Int {
        let last = textStorage.length - 1
        guard last >= 0, textStorage.string.hasSuffix(" ") else { return last + 1 }
        return textStorage.attribute(Self.isForMarker, at: last, effectiveRange: nil) == nil ? last + 1 : last
    }

    func list(of line: NSRange) -> NSTextList? {
        line.length > 0 ? textStorage.attributes(at: line.location, effectiveRange: nil).list : nil
    }

    private var lastLine: NSRange { (text as NSString).paragraphRange(for: NSRange(location: endOfWords, length: 0)) }

    /// What the app keeps. In a line without a list the space is nothing.
    var stored: AttributedString {
        let length = list(of: lastLine) == nil ? endOfWords : textStorage.length
        return textStorage.attributedSubstring(from: NSRange(location: 0, length: length)).stored
    }

    /// The lines of a list that stands right below another one of its kind, and that one. iOS counts them anew.
    private var separated: [(line: NSRange, list: NSTextList)] {
        var place = 0, above: NSTextList?, separated: [(NSRange, NSTextList)] = []
        while place < textStorage.length {
            let line = (text as NSString).paragraphRange(for: NSRange(location: place, length: 0)), list = list(of: line)
            if let list, let above, list !== above, list.style == above.style {
                separated.append((line, above))
            } else {
                above = list
            }
            place = NSMaxRange(line)
        }
        return separated
    }

    /// At the end of a text iOS draws a marker only when something stands behind it. So a space stands there as long as
    /// the last line belongs to a list, and nowhere else. Nobody writes behind it or selects it, and it is never one of the
    /// words. And lists of one kind that have come together are one, as they are stored.
    ///
    /// - Parameters:
    ///   - look: Of a last line without words that becomes an item right now.
    ///   - isOurs: Whether this belongs to a step of ours. What iOS has noted may have the space in it, and then it stays.
    func arrangeLists(next look: [NSAttributedString.Key: Any] = [:], isOurs: Bool = true) {
        let cursor = selectedRange, typed = typingAttributes
        let end = endOfWords, hasSpace = end < textStorage.length
        let look = lastLine.length > 0 ? textStorage.attributes(at: lastLine.location, effectiveRange: nil) : look
        if look.list == nil, hasSpace, isOurs {
            textStorage.deleteCharacters(in: NSRange(location: end, length: 1))
        } else if look.list != nil, !hasSpace {
            var space = look.filter { [.font, .foregroundColor, .paragraphStyle].contains($0.key) }
            space[Self.isForMarker] = true
            textStorage.append(NSAttributedString(string: " ", attributes: space))
        }
        for (line, list) in separated {
            textStorage.addAttribute(.paragraphStyle, value: NSParagraphStyle.line(of: list), range: line)
        }
        // The cursor stays where the words end.
        if selectedRange != cursor {
            selectedRange = cursor
            typingAttributes = typed
        }
    }

    /// The panel of iOS has changed lists. What somebody would see wrong is a step: a list for the empty last line is only
    /// in what comes next, and a number below another list counts anew.
    func arrangeListsOfIOS() {
        let isAtEnd = selectedRange == NSRange(location: textStorage.length, length: 0)
        let isHidden = isAtEnd && list(of: lastLine) == nil && typingAttributes.list != nil
        guard isHidden || separated.contains(where: { $0.list.style == .decimal }) else { return }
        change { arrangeLists(next: isHidden ? typingAttributes : [:]) }
    }

    /// A list from the panel of iOS has no space yet: outside of a step it would make iOS forget all of them. Without it
    /// the last words would take the list along when they go.
    func addSpace() {
        guard endOfWords == textStorage.length, list(of: lastLine) != nil else { return }
        change(isNext: true) { arrangeLists() }
    }

    /// What is typed next belongs to the line that somebody sees. A last line without a marker is in no list, though iOS
    /// gives it the look of the line before.
    func forgetHiddenLook() {
        typingAttributes[Self.isForMarker] = nil
        let line = (text as NSString).paragraphRange(for: selectedRange), list = list(of: line)
        if selectedRange.length == 0, typingAttributes.list !== list {
            typingAttributes[.paragraphStyle] = NSParagraphStyle.line(of: list)
        }
    }

    // MARK: Undo

    func trial(_ what: String) { RichTextTrial.say(what, in: self) }

    /// Way 1: nothing is dropped behind the space for a marker.
    override func closestPosition(to point: CGPoint) -> UITextPosition? {
        let place = super.closestPosition(to: point)
        guard RichTextTrial.flags.contains("way 1"), let place,
              let end = position(from: beginningOfDocument, offset: endOfWords), compare(place, to: end) == .orderedDescending
        else { return place }
        trial("the closest place is not behind the space")
        return end
    }

    /// Way 2: a space for a marker that is not the end any more goes.
    func takeSpacesAway() {
        var cursor = selectedRange
        for place in (0..<endOfWords).reversed() {
            let space = NSRange(location: place, length: 1)
            guard textStorage.attribute(Self.isForMarker, at: place, effectiveRange: nil) != nil,
                  textStorage.attributedSubstring(from: space).string == " " else { continue }
            textStorage.deleteCharacters(in: space)
            if place < cursor.location { cursor.location -= 1 }
        }
        if selectedRange != cursor { selectedRange = cursor }
    }

    /// iOS takes back what it has done in the text itself, and stops the app when the text is not as it was after that. So
    /// what we do takes the whole text along, and what iOS does not take back exactly we do ourselves.
    ///
    /// It is a step of its own, also when iOS has just typed in the same event. Another group has to be open then: iOS
    /// makes one for each event only, closes it at the end, and stops the app when there is none.
    ///
    /// - Parameters:
    ///   - isNext: Whether it is taken back together with what iOS has just done or does next.
    ///   - before: The text that comes back then, when it has changed already.
    func change(isNext: Bool = false, from before: Moment? = nil, _ edit: () -> Void) {
        trial("ours, isNext \(isNext)")
        if !isNext, let undoManager, undoManager.groupingLevel == 1, !undoManager.isUndoing, !undoManager.isRedoing {
            undoManager.endUndoGrouping()
            undoManager.beginUndoGrouping()
        }
        let (words, look, cursor) = before ?? now
        // An undo manager does not keep its target alive, but it keeps what the closure has.
        undoManager?.registerUndo(withTarget: words) { [weak self, words] _ in
            guard let self else { return }
            let all = NSRange(location: 0, length: textStorage.length)
            change { self.put(words, in: all, cursor: cursor, look: look) }
            delegate?.textViewDidChange?(self)
        }
        // Only now: when the text changes and no step is open, iOS forgets all of them.
        edit()
    }

    typealias Moment = (words: NSAttributedString, look: [NSAttributedString.Key: Any], cursor: Int)
    var now: Moment { (NSAttributedString(attributedString: textStorage), typingAttributes, NSMaxRange(selectedRange)) }

    /// Whether iOS is going to put something in that it does not take back exactly.
    var takesTextAlong = false

    /// iOS begins a step for what it pastes, and notes it there before it asks whether it may. Only now we are in the same
    /// step and in front of it: when iOS is done, everything is as it was.
    @objc func stepBegins(_ step: Notification) {
        guard takesTextAlong, step.object as? UndoManager === undoManager else { return }
        takesTextAlong = false
        change(isNext: true) {}
    }

    /// - Parameter look: How what is typed next looks. It does not belong to a link.
    func put(_ words: NSAttributedString, in place: NSRange, cursor: Int, look: [NSAttributedString.Key: Any]) {
        // The keyboard has to know what is in front of the cursor.
        inputDelegate?.textWillChange(self)
        textStorage.replaceCharacters(in: place, with: words)
        inputDelegate?.textDidChange(self)
        selectedRange = NSRange(location: cursor, length: 0)
        typingAttributes = look.filter { $0.key != .link }
    }

    func write(_ value: Any?, for key: NSAttributedString.Key, in words: NSRange) {
        guard words.length > 0 else { return }
        change {
            if let value {
                textStorage.addAttribute(key, value: value, range: words)
            } else {
                textStorage.removeAttribute(key, range: words)
            }
        }
    }

    // MARK: Formats

    // iOS tells its delegate about typed text only, and not when Delete takes the last marker away.

    override func deleteBackward() {
        // At the start of the text iOS ends the list, and does not note that.
        if selectedRange == NSRange(location: 0, length: 0), typingAttributes.list != nil {
            (delegate as? RichTextModel)?.setList(nil, in: self)
        } else {
            super.deleteBackward()
        }
        delegate?.textViewDidChange?(self)
    }

    /// What its delegate cuts itself, iOS does not put on the pasteboard.
    override func cut(_ sender: Any?) {
        copy(sender)
        super.cut(sender)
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

private extension [NSAttributedString.Key: Any] {
    var list: NSTextList? { (self[.paragraphStyle] as? NSParagraphStyle)?.textLists.last }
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
    /// What iOS pastes it has noted before it asks whether it may. Nobody says no then, or notes something in between.
    @ObservationIgnored private var isPaste = false
    /// While Writing Tools rewrite the text it is theirs, and what it says is not what somebody has chosen yet. It is left
    /// alone too while iOS moves words in it.
    @ObservationIgnored private var isRewritten = false
    /// The text before somebody dragged some of its words to another place in it.
    @ObservationIgnored private var dragged: TextView.Moment?
    /// The last pasted line when it is only a marker: how it looks, and how much is behind it.
    @ObservationIgnored private var bare: (look: [NSAttributedString.Key: Any], rest: Int)?

    /// A list throws the view of a row away and makes a new one, which shows nothing yet.
    func use(_ view: TextView) {
        self.view = view
        RichTextTrial.watch(view)
        text = nil
        isRewritten = false
        dragged = nil
    }

    func show(_ new: AttributedString, at category: UIContentSizeCategory) {
        guard let view, new != text || category != size.preferredContentSizeCategory else { return }
        size = UITraitCollection(preferredContentSizeCategory: category)
        let shown = new.shown(at: size)
        let isOther = new != text
        let isFirst = text == nil, cursor = view.selectedRange.location
        text = new
        pasted = nil
        bare = nil
        isPaste = false
        view.attributedText = shown
        view.arrangeLists(next: look(ofMarkerBehind: shown, in: new) ?? [:])
        if isOther { start = (new, view.stored) }
        if !isFirst {
            view.selectedRange = NSRange(location: min(cursor, view.endOfWords), length: 0)
            // What was done to another text is not taken back in this one.
            view.undoManager?.removeAllActions()
        }
        if view.textStorage.length == 0 {
            view.typingAttributes = AttributedString.look(
                .preferredFont(forTextStyle: .body, compatibleWith: size), .line(of: nil)
            )
        }
    }

    // MARK: Lists

    /// How a last line looks that has nothing but its marker. None of its words can say that.
    private func look(
        ofMarkerBehind shown: NSAttributedString, in text: AttributedString, after last: NSTextList? = nil
    ) -> [NSAttributedString.Key: Any]? {
        let line = String(text.characters.reversed().prefix { !$0.isNewline }.reversed())
        guard let marker = ListMarker.at(startOf: line), marker.length == line.count else { return nil }
        let before = shown.length > 0 ? shown.attributes(at: shown.length - 1, effectiveRange: nil).list : last
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: size)
        return AttributedString.look(font, .line(of: marker.list(after: before)))
    }

    /// Somebody has typed or pasted a marker: from here on the line belongs to a list, as it does when it is opened again.
    private func beginList() {
        let pasted = self.pasted
        self.pasted = nil
        guard let view, view.markedTextRange == nil else { return }
        let words = view.text as NSString
        // Words that somebody drags to another line are gone from where they were.
        guard pasted?.place ?? 0 <= view.endOfWords else { return }
        let cursor = pasted.map { NSRange(location: max($0.place, view.endOfWords - $0.rest), length: 0) }
            ?? view.selectedRange
        var line = words.paragraphRange(for: pasted.map { NSRange(location: $0.place, length: 0) } ?? cursor)
        var start = pasted?.place ?? line.location
        // iOS puts an empty line in front of what is pasted into the empty last line.
        if pasted != nil, text(in: line) == "\n", NSMaxRange(line) < words.length {
            start = NSMaxRange(line)
            line = line.union(words.paragraphRange(for: NSRange(location: start, length: 0)))
        }
        // Words that come from further up in the same text leave something else here, which has to stay.
        guard let marker = ListMarker.at(startOf: text(in: NSRange(location: start, length: NSMaxRange(line) - start))),
              text(in: NSRange(location: line.location, length: start - line.location)).allSatisfy(\.isNewline)
        else { return }
        let taken = start - line.location + marker.length
        // Further behind, the marker is one that somebody has taken back.
        let isTyped = view.typingAttributes.list == nil
            && cursor == NSRange(location: line.location + taken, length: 0)
        guard isTyped || pasted != nil else { return }
        let style = pasted?.style ?? .line(of: marker.list(after: list(before: line)))
        var look = view.typingAttributes
        // Of several pasted lines the cursor is in the last one.
        if NSMaxRange(words.paragraphRange(for: cursor)) == NSMaxRange(line) { look[.paragraphStyle] = style }
        let item = NSMutableAttributedString(attributedString: view.textStorage.attributedSubstring(from: line))
        item.deleteCharacters(in: NSRange(location: 0, length: taken))
        item.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: item.length))
        let place = max(line.location, cursor.location - taken)
        replace(line, with: item, cursor: place, look: look)
        guard pasted != nil else { return }
        // iOS still sets the cursor after a paste, and in front of the line when that is another one by then.
        let all = view.text
        Task { if view.text == all { view.selectedRange = NSRange(location: place, length: 0) } }
    }

    /// The last pasted line has only its marker, so what is behind it is its item.
    private func begin(_ look: [NSAttributedString.Key: Any], rest: Int) {
        guard let view, let style = look[.paragraphStyle] else { return }
        let place = NSRange(location: max(0, view.endOfWords - rest), length: 0)
        view.change(isNext: true) {
            let line = (view.text as NSString).paragraphRange(for: place)
            view.textStorage.addAttribute(.paragraphStyle, value: style, range: line)
            view.arrangeLists(next: line.length > 0 ? [:] : look)
            view.forgetHiddenLook()
        }
    }

    private func replace(
        _ words: NSRange, with new: NSAttributedString, cursor: Int, look: [NSAttributedString.Key: Any]
    ) {
        guard let view else { return }
        view.change {
            view.put(new, in: words, cursor: cursor, look: look)
            view.arrangeLists(next: cursor == view.textStorage.length ? look : [:])
        }
    }

    private func list(before lines: NSRange) -> NSTextList? {
        guard let view, lines.location > 0 else { return nil }
        return view.textStorage.attributes(at: lines.location - 1, effectiveRange: nil).list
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
            let new = LinkDraft(words: words, name: text(in: words))
            return [UIAction(title: word("加入連結", in: "RichText")) { [weak self] _ in self?.ask(for: new) }]
        }
        return [
            UIAction(title: word("編輯連結", in: "RichText")) { [weak self] _ in self?.ask(for: link) },
            UIAction(title: word("移除連結", in: "RichText")) { [weak self] _ in
                guard let self, let view, let words = place(of: link) else { return }
                view.write(nil, for: .link, in: words)
                textViewDidChange(view)
            }
        ]
    }

    private func ask(for link: LinkDraft) {
        goesOn = view?.isFirstResponder == true
        draft = link
    }

    /// The app may have given another text while the menu or the sheet was open. Then the words are somewhere else, or
    /// gone.
    private func place(of link: LinkDraft) -> NSRange? {
        guard let view else { return nil }
        let all = view.text as NSString
        if NSMaxRange(link.words) <= all.length, text(in: link.words) == link.written { return link.words }
        let found = all.range(of: link.written)
        return found.location == NSNotFound ? nil : found
    }

    func write(_ link: LinkDraft) {
        guard let view, let url = link.url else { return }
        // A link whose words are gone comes to where the cursor is.
        var words = place(of: link) ?? NSRange(location: view.selectedRange.location, length: 0)
        let name = link.name.isEmpty ? link.address : link.name
        view.change {
            if name != text(in: words) {
                let look = words.length > 0
                    ? view.textStorage.attributes(at: words.location, effectiveRange: nil) : view.typingAttributes
                let new = NSAttributedString(string: name, attributes: look)
                view.put(new, in: words, cursor: words.location + new.length, look: look)
                words.length = new.length
            }
            view.textStorage.addAttribute(.link, value: url, range: words)
            view.selectedRange = NSRange(location: NSMaxRange(words), length: 0)
        }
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
        view.write(line, for: .strikethroughStyle, in: view.selectedRange)
        view.typingAttributes[.strikethroughStyle] = line
        textViewDidChange(view)
    }

    func setList(_ list: UITextFormattingViewController.TextList?, in view: TextView) {
        let styles: [UITextFormattingViewController.TextList: NSTextList.MarkerFormat] = [
            .disc: .disc, .hyphen: .hyphen, .decimal: .decimal,
        ]
        // At the end of the words the last item is meant too, which may have none.
        let start = view.selectedRange.location, end = NSMaxRange(view.selectedRange)
        let words = NSRange(location: start, length: (end == view.endOfWords ? view.textStorage.length : end) - start)
        let lines = (view.text as NSString).paragraphRange(for: words)
        let marker = list.flatMap { styles[$0] }.map { ListMarker(style: $0) }
        let style = NSParagraphStyle.line(of: marker?.list(after: self.list(before: lines)))
        let isAtEnd = view.selectedRange == NSRange(location: view.textStorage.length, length: 0)
        view.change {
            view.textStorage.addAttribute(.paragraphStyle, value: style, range: lines)
            view.typingAttributes[.paragraphStyle] = style
            view.arrangeLists(next: isAtEnd ? view.typingAttributes : [:])
        }
        textViewDidChange(view)
    }

    /// Return in a list begins the next item, and Delete makes one line of two. Each line stays what it was: one that is
    /// joined to others looks like the first, and when whole lines go in front of it, like itself. iOS does both, but it
    /// puts a space into the new item without noting it, and gives back the Return that was deleted and not the list of the
    /// line behind it.
    private func edit(_ words: NSRange, typing typed: String) {
        guard let view else { return }
        let storage = view.textStorage, all = storage.string as NSString, end = NSMaxRange(words)
        let first = all.paragraphRange(for: NSRange(location: words.location, length: 0))
        let last = all.paragraphRange(for: NSRange(location: end, length: 0))
        let rest = NSRange(location: end, length: NSMaxRange(last) - end)
        let inFront = storage.attributes(at: max(first.location, words.location - 1), effectiveRange: nil)
        var behind = last.length > 0 ? storage.attributes(at: last.location, effectiveRange: nil) : inFront
        if last.length == 0 { behind[.paragraphStyle] = NSParagraphStyle.line(of: nil) }
        let hasWords = !text(in: rest).allSatisfy(\.isWhitespace)
        // A single Return goes back to the line before, and an item without words is one.
        let isWhole = first.location == words.location
            && (words.length > 1 ? end == last.location || hasWords : inFront.list == nil && hasWords)
        var look = typed.isEmpty ? isWhole ? behind : inFront : view.typingAttributes
        let new = NSMutableAttributedString(string: typed, attributes: look.filter { $0.key != .link })
        new.append(storage.attributedSubstring(from: rest))
        if !typed.isEmpty { look[.paragraphStyle] = behind[.paragraphStyle] }
        let cursor = (typed as NSString).length
        new.addAttribute(
            .paragraphStyle, value: look[.paragraphStyle] ?? NSParagraphStyle.line(of: nil),
            range: NSRange(location: cursor, length: new.length - cursor)
        )
        replace(NSUnionRange(words, rest), with: new, cursor: words.location + cursor, look: look)
        textViewDidChange(view)
    }

    private func hasLines(_ words: NSRange) -> Bool {
        guard let storage = view?.textStorage, text(in: words).contains(where: \.isNewline) else { return false }
        var hasLists = false
        storage.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: storage.length)) { style, _, _ in
            hasLists = hasLists || (style as? NSParagraphStyle)?.textLists.isEmpty == false
        }
        return hasLists
    }

    /// Whether something is taken back right now, or done again.
    private var isStep: Bool {
        let undo = view?.undoManager
        return undo?.isUndoing == true || undo?.isRedoing == true
    }
}

extension RichTextModel: UITextViewDelegate {
    /// What touches one line is left to iOS. Of several lines it does not give back which list each of them was in: there
    /// Return, Delete and Cut are ours, and what is typed or pasted takes the text along as it was.
    func textView(_ textView: UITextView, shouldChangeTextIn words: NSRange, replacementText typed: String) -> Bool {
        view?.trial("asks \(words) \(typed.debugDescription) isPaste \(isPaste)")
        guard let view, view.markedTextRange == nil, !isStep, !isPaste, !isRewritten else { return true }
        if typed == "\n", view.typingAttributes.list != nil {
            // Return ends the list in an item without words, and begins the next item everywhere else.
            let line = text(in: (view.text as NSString).paragraphRange(for: words))
            let isEnd = words.length == 0 && line.allSatisfy(\.isWhitespace)
            if isEnd { setList(nil, in: view) } else { edit(words, typing: typed) }
            return false
        }
        // A key that deletes forward does not take the space for the marker.
        let end = view.endOfWords
        if typed.isEmpty, NSMaxRange(words) > end {
            if words.location < end { edit(NSRange(location: words.location, length: end - words.location), typing: "") }
            return false
        }
        let gone = text(in: words), line = (view.text as NSString).paragraphRange(for: words)
        // iOS puts a space into an item that loses its last word, and does not note it. It also asks when nothing goes.
        let item = text(in: NSRange(location: line.location, length: min(NSMaxRange(line), end) - line.location))
        let isEmptied = !gone.isEmpty && view.list(of: line) != nil && item.trimmingCharacters(in: .newlines) == gone
        if typed.isEmpty, isEmptied || hasLines(words) {
            edit(words, typing: "")
            return false
        }
        prepare(words, for: typed)
        return true
    }

    /// Before somebody types over several lines, or several of them.
    private func prepare(_ words: NSRange, for typed: String) {
        guard let view else { return }
        if typed.contains(where: \.isNewline) {
            if typed.count > 1 || hasLines(words) { view.change {} }
        } else if hasLines(words) {
            // The last line comes to the first and looks like it, also when iOS does this again together with a Return.
            let line = (view.text as NSString).paragraphRange(for: words)
            let last = (view.text as NSString).paragraphRange(for: NSRange(location: NSMaxRange(words), length: 0))
            let style = NSParagraphStyle.line(of: view.list(of: line)), lines = NSUnionRange(line, last)
            view.change { view.textStorage.addAttribute(.paragraphStyle, value: style, range: lines) }
        }
        view.addSpace()
    }

    func textViewDidChange(_ view: UITextView) {
        self.view?.trial("changed")
        guard let view = self.view, !isRewritten else { return }
        if view.markedTextRange == nil {
            view.forgetHiddenLook()
            // Outside of a step it would make iOS forget all of them, and what comes back is arranged already.
            if !isStep, view.undoManager?.groupingLevel != 0 { view.arrangeLists(isOurs: false) }
        }
        isPaste = false
        if let bare, !isStep { begin(bare.look, rest: bare.rest) }
        bare = nil
        var stored = view.stored
        // Only what somebody types or pastes begins a list. A marker that an undo brings back stays as it was written.
        if !isStep, pasted != nil || stored.characters.count > text?.characters.count ?? 0 {
            beginList()
            stored = view.stored
        }
        let new = stored == start?.stored ? start?.given ?? stored : stored
        guard new != text else { return }
        text = new
        store(new)
        view.trial("stores \(String(new.characters).debugDescription)")
    }

    func textViewWritingToolsWillBegin(_ textView: UITextView) {
        isRewritten = true
        view?.takesTextAlong = true
    }

    func textViewWritingToolsDidEnd(_ textView: UITextView) {
        isRewritten = false
        view?.takesTextAlong = false
        view?.arrangeListsOfIOS()
        textViewDidChange(textView)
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
        view?.arrangeListsOfIOS()
        textViewDidChange(textView)
        (textView as? TextView)?.formatBar?.isHidden = false
    }

    func textViewDidChangeSelection(_ view: UITextView) {
        if view.markedTextRange == nil, !isRewritten, let view = self.view {
            let end = view.endOfWords, words = view.selectedRange
            guard NSMaxRange(words) <= end else {
                view.selectedRange = NSRange(location: min(words.location, end), length: max(0, end - words.location))
                return
            }
            view.forgetHiddenLook()
        }
        // What is typed behind a link or in front of it does not belong to it.
        let place = view.selectedRange.location
        if let link = link(at: view.selectedRange),
           NSMaxRange(link.words) == place || (link.words.location == place && view.selectedRange.length == 0) {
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
        // A group of their own: those of iOS have icons, and in one group all have them or none.
        let ours = UIMenu(options: .displayInline, children: commands(at: textItem.range))
        return .init(menu: defaultMenu.replacingChildren(defaultMenu.children + [ours]))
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
        let new = itemStrings.reduce(into: AttributedString()) { $0 += $1.stored }
        guard let view else { return new.shown(at: size) }
        let before = view.textRange(from: view.beginningOfDocument, to: textRange.start)
        let cursor = before.flatMap { view.text(in: $0) }?.utf16.count ?? 0
        let line = (view.text as NSString).paragraphRange(for: NSRange(location: cursor, length: 0))
        let inFront = text(in: NSRange(location: line.location, length: cursor - line.location))
        // What is dropped may come somewhere else than where the cursor is.
        var look = view.typingAttributes
        if cursor != view.selectedRange.location {
            let there = line.length > 0 ? view.textStorage.attributes(at: line.location, effectiveRange: nil) : [:]
            look = AttributedString.look(
                .preferredFont(forTextStyle: .body, compatibleWith: size), .line(of: there.list)
            )
        }
        look[.link] = nil
        let isInList = look.list != nil
        let isAtStart = inFront.isEmpty
        let above = list(before: line)
        // iOS says only where it pastes, and not that the selected words go.
        let gone = cursor == view.selectedRange.location ? view.selectedRange : NSRange(location: cursor, length: 0)
        let rest = max(0, view.endOfWords - NSMaxRange(gone))
        let words = NSMutableAttributedString(attributedString: new.shown(at: size, after: above))
        let hasWholeLines = words.string.contains(where: \.isNewline)
        let last = self.look(ofMarkerBehind: words, in: new, after: above)
        let first = (words.string as NSString).paragraphRange(for: NSRange(location: 0, length: 0))
        let firstLook = first.length > 0 ? words.attributes(at: 0, effectiveRange: nil) : last
        let own = firstLook?[.paragraphStyle] as? NSParagraphStyle
        words.addAttribute(.paragraphStyle, value: look[.paragraphStyle] ?? NSParagraphStyle.line(of: nil), range: first)
        view.trial("gets \(words.string.debugDescription) for \(gone)")
        // What iOS moves within the text it does not note, and it is arranged afterwards.
        guard dragged == nil else {
            if isAtStart, hasWholeLines, let own { words.addAttribute(.paragraphStyle, value: own, range: first) }
            return words
        }
        bare = hasWholeLines ? last.map { ($0, rest) } : nil
        defer {
            // Nothing is left of a picture, or of a marker that comes into an item. Then iOS does nothing.
            isPaste = words.length > 0
            view.takesTextAlong = isPaste && (hasWholeLines || hasLines(gone))
        }
        guard let own, let marker = ListMarker.at(startOf: String(new.characters.prefix { !$0.isNewline }))
        else { return words }
        // The marker that iOS draws is not one of the words that somebody has copied.
        let isWritten = itemStrings.first { $0.length > 0 }
            .map { $0.attributes(at: 0, effectiveRange: nil).list == nil } ?? false
        // The line begins its list once it is there: what iOS puts in front of it would be an item without words.
        if isAtStart, hasWholeLines || (isWritten && !isInList) {
            pasted = (cursor, own, rest)
        } else if isAtStart || !isWritten {
            return words
        }
        words.insert(NSAttributedString(string: String(new.characters.prefix(marker.length)), attributes: look), at: 0)
        return words
    }
}

extension RichTextModel: UITextDropDelegate {
    func textDroppableView(_ textDroppableView: any UIView & UITextDroppable, willPerformDrop drop: any UITextDropRequest) {
        guard let view else { return }
        let place = view.offset(from: view.beginningOfDocument, to: drop.dropPosition)
        let isFast: Bool = drop.suggestedProposal.useFastSameViewOperations
        view.trial("drops at \(place) of \(view.endOfWords), from the same text \(drop.isSameView), fast \(isFast)")
        guard drop.isSameView else { return }
        dragged = view.now
        isRewritten = true
    }

    func textDroppableView(_ textDroppableView: any UIView & UITextDroppable, dropSessionDidEnd session: any UIDropSession) {
        guard let view else { return }
        view.trial("the drop is over, it was noted before \(dragged != nil)")
        defer { view.trial("after the drop") }
        let flags = RichTextTrial.flags
        guard let dragged else {
            // From another text. A step of its own.
            guard flags.contains("way 2") else { return }
            view.change {
                view.takeSpacesAway()
                view.arrangeLists()
            }
            return textViewDidChange(view)
        }
        self.dragged = nil
        isRewritten = false
        if flags.contains("way 0") {
            if !dragged.words.isEqual(to: view.textStorage) { view.change(from: dragged) { view.arrangeLists() } }
        } else if view.undoManager?.canUndo == true {
            view.trial("iOS has not forgotten its steps")
        } else {
            if flags.contains("way 2") { view.takeSpacesAway() }
            view.arrangeLists()
            if dragged.words.stored != view.stored { view.change(from: dragged) {} }
        }
        textViewDidChange(view)
    }
}

/// Trial, not for the work branch: what iOS does in a text view, in its order.
@MainActor
public enum RichTextTrial {
    /// What is tried, as the test wrote it before it started the app.
    private(set) static var flags = "way 0"

    @discardableResult
    static func readFlags() -> String {
        flags = (try? String(contentsOfFile: "/tmp/richtext-way", encoding: .utf8)) ?? "way 0"
        return flags
    }

    public static func say(_ what: String, in view: UITextView) {
        write("\(what) | \(state(of: view))", to: "/tmp/richtext-trial.log")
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
        Task { [weak view] in
            var last = ""
            while let view {
                let now = state(of: view)
                if now != last { say("now", in: view) }
                last = now
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    static func name(of someone: Any?) -> String {
        guard let someone else { return "nobody" }
        return String(describing: type(of: someone))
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
