import SpecRecorder
import SwiftUI

/// Formatted text that people read and write in the same place: a row of a `List` or a `Form`. It looks like
/// `RichText`, a tap starts to write where the finger was, and a tap on a link opens it as long as nobody writes. The
/// row grows with the text and the page scrolls. Formats are in the menu of iOS for text, and while somebody writes
/// behind a button above the keyboard; a link is added in the menu too. A line that starts with `- ` or `1. ` begins
/// a list. The text stays as it is until somebody changes it. Rules: RichText.spec.md.
public struct RichTextEditor: View {
    private let title: String
    private let prompt: String
    @Binding private var text: AttributedString

    @State private var model = RichTextModel()

    /// - Parameters:
    ///   - title: What VoiceOver calls the text.
    ///   - prompt: Shown while there is no text. Without one the title is, as in a `TextField`.
    public init(
        _ title: LocalizedStringResource, text: Binding<AttributedString>, prompt: LocalizedStringResource? = nil
    ) {
        self.init(String(localized: title), text: text, prompt: prompt.map { String(localized: $0) })
    }

    @_disfavoredOverload
    public init(_ title: String, text: Binding<AttributedString>, prompt: String? = nil) {
        self.title = title
        self.prompt = prompt ?? title
        _text = text
    }

    public var body: some View {
        RichTextView(text: text, model: model, title: title, prompt: prompt, store: { text = $0 })
            .sheet(item: $model.draft, onDismiss: { model.goOnWriting() }) { link in
                LinkSheet(link) { model.write($0) }
                    // What a bar of ours writes for the cards of the page (`CardMargins`) is not for a sheet.
                    .contentMargins(.all, nil, for: .scrollContent)
            }
            .spec(
                "RichTextEditor",
                label: title,
                tokens: [.font(.body), .foreground("Color(.label)", Color(.label))],
                usage: "RichTextEditor(\"\(title)\", text: $text)"
            )
    }
}
