import SwiftUI
import UIKit

/// What a line of a list starts with. In the text of the app it is written out, so that the text can be stored, copied
/// and sent as it is. In the text view the line belongs to a list of iOS instead, which draws the marker.
struct ListMarker: Equatable {
    var style: NSTextList.MarkerFormat
    var number = 1
    /// How many characters of the line it takes, with the space behind it.
    var length = 2

    var text: String {
        switch style {
        case .decimal: "\(number). "
        case .hyphen: "- "
        default: "• "
        }
    }

    /// Reads `• `, `* `, `- ` and `1. ` at the start of a line.
    static func at(startOf line: some StringProtocol) -> ListMarker? {
        guard let space = line.firstIndex(of: " ") else { return nil }
        let word = line[..<space]
        if ["•", "*"].contains(String(word)) { return ListMarker(style: .disc) }
        if word == "-" { return ListMarker(style: .hyphen) }
        // `01.` and `+1.` would be stored as another number than somebody has written.
        guard let number = Int(word.dropLast()), (0...999).contains(number), word == "\(number)." else { return nil }
        return ListMarker(style: .decimal, number: number, length: word.count + 1)
    }

    /// The list of the line before when this line goes on with it, or a new one.
    func list(after last: NSTextList?) -> NSTextList {
        if let last, last.style == style { return last }
        // The panel of iOS puts a period behind the number.
        let list = NSTextList(markerFormat: style == .decimal ? .init("{decimal}.") : style, options: 0)
        list.startingItemNumber = number
        return list
    }
}

extension NSTextList {
    /// One of the three styles that iOS offers for a list. A format may have more around its name, such as a period.
    var style: MarkerFormat {
        let others: [MarkerFormat] = [.decimal, .hyphen]
        return others.first { markerFormat.rawValue.contains($0.rawValue) } ?? .disc
    }
}

extension NSParagraphStyle {
    static func line(of list: NSTextList?) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.textLists = list.map { [$0] } ?? []
        return style
    }
}

extension AttributedString {
    /// The text as the text view of iOS shows it. Its first line goes on with the list of the line before.
    func shown(at size: UITraitCollection, after last: NSTextList? = nil) -> NSAttributedString {
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: size)
        let result = NSMutableAttributedString()
        var list = last
        var style = NSParagraphStyle.line(of: nil)
        let lines = characters.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        for (index, line) in lines.enumerated() {
            if index > 0 {
                // The end of a line belongs to it.
                result.append(NSAttributedString(string: "\n", attributes: Self.look(font, style)))
            }
            let marker = ListMarker.at(startOf: String(line))
            list = marker?.list(after: list)
            style = .line(of: list)
            let start = characters.index(line.startIndex, offsetBy: marker?.length ?? 0)
            for run in self[start..<line.endIndex].runs {
                let intent = run.inlinePresentationIntent ?? []
                var look = Self.look(font.with(intent), style)
                look[.link] = run.link
                // SwiftUI has another one of its own.
                let isUnderlined = run.swiftUI.underlineStyle != nil
                look[.underlineStyle] = (run.uiKit.underlineStyle ?? (isUnderlined ? .single : nil))?.rawValue
                if intent.contains(.strikethrough) {
                    look[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                }
                result.append(NSAttributedString(string: String(self[run.range].characters), attributes: look))
            }
        }
        return result
    }

    static func look(_ font: UIFont, _ style: NSParagraphStyle) -> [NSAttributedString.Key: Any] {
        [.font: font, .foregroundColor: UIColor.label, .paragraphStyle: style]
    }
}

extension NSAttributedString {
    /// What the app keeps: which words are emphasised instead of fonts, so that it does not depend on how large the
    /// text was on the screen, lines under them, links, and the markers of the lists. Nothing else.
    ///
    /// - Parameter plain: The font of words without formats here. With Bold Text that one is bold too.
    func stored(over plain: UIFont) -> AttributedString {
        var result = AttributedString()
        var last: (list: NSTextList, number: Int)?
        var place = 0
        while place < length {
            let line = (string as NSString).paragraphRange(for: NSRange(location: place, length: 0))
            place = NSMaxRange(line)
            var kept = [line]
            let style = attribute(.paragraphStyle, at: line.location, effectiveRange: nil) as? NSParagraphStyle
            if let list = style?.textLists.last {
                let goesOn = last?.list.style == list.style
                let number = goesOn ? (last?.number ?? 0) + 1 : list.startingItemNumber
                last = (list, number)
                result += AttributedString(ListMarker(style: list.style, number: number).text)
                // iOS puts a space into the item that Return begins, and leaves it behind the words.
                let all = (string as NSString).substring(with: line)
                let words = all.last?.isNewline == true ? all.dropLast() : all[...]
                let spaces = words.reversed().prefix { $0 == " " }.count, count = words.utf16.count
                kept = [
                    NSRange(location: line.location, length: count - spaces),
                    NSRange(location: line.location + count, length: line.length - count),
                ]
            } else {
                last = nil
            }
            for words in kept {
                enumerateAttributes(in: words) { look, range, _ in
                    // A picture that somebody has pasted is one character.
                    let text = (string as NSString).substring(with: range).replacing("\u{FFFC}", with: "")
                    var part = AttributedString(text)
                    part.inlinePresentationIntent = Self.intent(in: look, over: plain)
                    part.link = look[.link] as? URL ?? (look[.link] as? String).flatMap { LinkDraft.url(written: $0) }
                    // Links from other apps often bring the line of a link with them.
                    if part.link == nil, Self.hasLine(.underlineStyle, in: look) { part.uiKit.underlineStyle = .single }
                    result += part
                }
            }
        }
        return result
    }

    /// Words that were copied without formats get the look of what is typed where they come, also its list. A line of them
    /// that has a marker already is in the list of that one only:
    /// https://developer.apple.com/documentation/uikit/uitextpasteitem/defaultattributes
    func withWrittenMarkers(in list: NSTextList?) -> NSAttributedString {
        guard let list else { return self }
        let all = string as NSString, words = NSMutableAttributedString(attributedString: self)
        var place = 0
        while place < length {
            let line = all.paragraphRange(for: NSRange(location: place, length: 0))
            let style = attribute(.paragraphStyle, at: place, effectiveRange: nil) as? NSParagraphStyle
            if style?.textLists.last === list, ListMarker.at(startOf: all.substring(with: line)) != nil {
                words.addAttribute(.paragraphStyle, value: NSParagraphStyle.line(of: nil), range: line)
            }
            place = NSMaxRange(line)
        }
        return words
    }

    /// Which words are emphasised, by the font that was set.
    static func intent(in look: [NSAttributedString.Key: Any], over plain: UIFont) -> InlinePresentationIntent? {
        let fonts = [look[.original], look[.font]].compactMap { $0 as? UIFont }
        let isItalic = fonts.contains { $0.fontDescriptor.symbolicTraits.contains(.traitItalic) }
        let isBold = plain.isBold && RichTextTrial.way != 1
            ? fonts.first.map { $0.weight > plain.with(isItalic ? .emphasized : []).weight } ?? false
            : fonts.contains(where: \.isBold)
        var intent: InlinePresentationIntent = []
        if isBold { intent.insert(.stronglyEmphasized) }
        if isItalic { intent.insert(.emphasized) }
        if hasLine(.strikethroughStyle, in: look) { intent.insert(.strikethrough) }
        return intent.isEmpty ? nil : intent
    }

    private static func hasLine(_ line: NSAttributedString.Key, in look: [NSAttributedString.Key: Any]) -> Bool {
        (look[line] as? Int ?? 0) != 0
    }
}

extension NSAttributedString.Key {
    /// For Chinese, iOS puts another font in the place of the one that was set, and keeps that one here.
    static let original = NSAttributedString.Key("NSOriginalFont")
}

extension UIFont {
    /// Of words without formats this is so when the phone shows all text bold:
    /// https://developer.apple.com/documentation/uikit/uitraitcollection/legibilityweight
    var isBold: Bool { fontDescriptor.symbolicTraits.contains(.traitBold) }

    /// To a tenth. Two that look the same can be a little apart.
    var weight: Double {
        let traits = fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
        return (((traits?[.weight] as? NSNumber)?.doubleValue ?? 0) * 10).rounded() / 10
    }

    /// This font of words without formats, with what is emphasised. When those are bold already, bold ones are heavier.
    func with(_ intent: InlinePresentationIntent) -> UIFont {
        if RichTextTrial.way == 2, let font = RichTextTrial.fonts[intent.rawValue & 3] { return font }
        let isHeavier = isBold && intent.contains(.stronglyEmphasized) && RichTextTrial.way != 1
        let font: UIFont = isHeavier ? .systemFont(ofSize: pointSize, weight: .heavy) : self
        var traits = font.fontDescriptor.symbolicTraits
        if intent.contains(.stronglyEmphasized) { traits.insert(.traitBold) }
        if intent.contains(.emphasized) { traits.insert(.traitItalic) }
        return font.fontDescriptor.withSymbolicTraits(traits).map { UIFont(descriptor: $0, size: 0) } ?? font
    }
}

/// Trial, not for the work branch: 0 is as it is now, 1 as before Bold Text was looked at, 2 with the fonts of SwiftUI.
enum RichTextTrial {
    nonisolated(unsafe) static var way = (try? String(contentsOfFile: "/tmp/richtext-way", encoding: .utf8))
        .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
    nonisolated(unsafe) static var fonts: [UInt: UIFont] = [:]

    static func find(in context: Font.Context) {
        let all: [(UInt, Font)] = [(0, .body), (1, .body.italic()), (2, .body.bold()), (3, .body.bold().italic())]
        for (intent, font) in all { fonts[intent] = font.resolve(in: context).ctFont as UIFont }
    }
}
