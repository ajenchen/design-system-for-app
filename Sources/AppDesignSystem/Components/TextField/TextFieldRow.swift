import SpecRecorder
import SwiftUI

/// A named text field in a form: the `LabeledContent` of iOS around a `TextField`, with the clear button of iOS. With
/// something else beside the field, or for a password, write the `LabeledContent` yourself. Rules: TextField.spec.md.
public struct TextFieldRow: View {
    private let title: String
    @Binding private var text: String
    private let prompt: String?

    /// - Parameter prompt: An example, or 「必填」 or 「選填」.
    public init(_ title: LocalizedStringResource, text: Binding<String>, prompt: LocalizedStringResource? = nil) {
        self.init(String(localized: title), text: text, prompt: prompt.map { String(localized: $0) })
    }

    @_disfavoredOverload
    public init(_ title: String, text: Binding<String>, prompt: String? = nil) {
        self.title = title
        _text = text
        self.prompt = prompt
    }

    public var body: some View {
        LabeledContent(title) {
            TextField(title, text: $text, prompt: prompt.map { Text($0) })
                .clearButton()
        }
        // `.rows(.fromTop)` makes one element of a name and its value, and takes the keyboard away when the text gets
        // another size.
        .labeledContentStyle(.automatic)
        .spec(
            "TextFieldRow",
            label: title,
            tokens: [.font(.body)],
            usage: "TextFieldRow(\"\(title)\", text: $text\(prompt.map { ", prompt: \"\($0)\"" } ?? ""))"
        )
    }
}
