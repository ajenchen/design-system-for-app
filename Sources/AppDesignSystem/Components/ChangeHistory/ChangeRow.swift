import SpecRecorder
import SwiftUI

/// One entry of a history, as in the activity of Pages: who, what is different now, in words, and below it when.
/// Rules: ChangeHistory.spec.md.
public struct ChangeRow: View {
    private let sentences: [String]
    private let author: PersonItem
    private let date: Date

    /// - Parameter summary: What happened, in one sentence: 「新增了這件器材」.
    public init(_ summary: String, by author: PersonItem, at date: Date) {
        self.init(sentences: [summary], author: author, date: date)
    }

    /// - Parameter changes: Everything that was changed in one go, a sentence each.
    public init(_ changes: [FieldChange], by author: PersonItem, at date: Date) {
        self.init(sentences: changes.flatMap(\.sentences), author: author, date: date)
    }

    private init(sentences: [String], author: PersonItem, date: Date) {
        self.sentences = sentences
        self.author = author
        self.date = date
    }

    public var body: some View {
        // The section already says which day it was.
        let time = date.formatted(date: .omitted, time: .shortened)
        RowStack(.fromTop) {
            Avatar(author.avatar, size: .activity).rowPart(.picture)
            Text(text)
                .spec(
                    "Text",
                    label: String(text.characters),
                    tokens: [.font(.subheadline), .foreground(".secondary", .secondary)]
                )
                .rowPart(.name)
            Text(time)
                .font(.caption)
                .foregroundStyle(.secondary)
                .spec("Text", label: time, tokens: [.font(.caption), .foreground(".secondary", .secondary)])
                .rowPart(.note)
        }
        .accessibilityElement(children: .combine)
        .spec(
            "ChangeRow",
            label: author.name,
            usage: "ChangeRow([FieldChange(…)], by: change.author, at: change.date)"
        )
    }

    /// The first sentence begins with who it was. Each language says in the strings file what stands between them.
    private var text: AttributedString {
        let changes = sentences.joined(separator: "\n")
        var text = AttributedString(word("\(author.name)\(changes)"))
        text.font = Font.subheadline
        text.foregroundColor = Color.secondary
        if let name = text.range(of: author.name) {
            text[name].font = Font.subheadline.weight(.semibold)
            text[name].foregroundColor = Color.primary
        }
        return text
    }
}
