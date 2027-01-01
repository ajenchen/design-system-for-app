import SpecRecorder
import SwiftUI

/// Formatted text to read: paragraphs, emphasised words, links and lists. Rules: RichText.spec.md.
public struct RichText: View {
    private let text: AttributedString

    @State private var model = RichTextModel()

    /// - Parameter text: Each line is a paragraph. A line that starts with `• `, `- ` or `1. ` is part of a list.
    public init(_ text: AttributedString) {
        self.text = text
    }

    public var body: some View {
        RichTextView(text: text, model: model)
            .spec(
                "RichText",
                label: String(text.characters.prefix(12)),
                tokens: [.font(.body), .foreground("Color(.label)", Color(.label))],
                usage: "RichText(text)"
            )
    }
}
