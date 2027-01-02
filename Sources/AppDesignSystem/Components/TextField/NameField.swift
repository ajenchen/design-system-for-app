import SpecRecorder
import SwiftUI

/// A name that people write where it stands, such as that of a page. A long one goes on in the next line, but it is one
/// paragraph: Return ends it. Font and colour come from outside. Rules: TextField.spec.md.
public struct NameField: View {
    private let title: String
    @Binding private var text: String
    private let prompt: String?

    @FocusState private var isFocused: Bool

    /// - Parameter title: What VoiceOver calls it, and what stands there while it is empty and has no `prompt`.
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
        TextField(title, text: $text, prompt: prompt.map { Text($0) }, axis: .vertical)
            .accessibilityLabel(title)
            .focused($isFocused)
            .staysInSight()
            .onChange(of: text) { old, new in
                guard let (name, isReturn) = Self.inOneParagraph(new, after: old) else { return }
                text = name
                if isReturn { isFocused = false }
            }
            .spec("NameField", label: title, usage: "NameField(\"\(title)\", text: $text)")
    }

    /// In a field that grows, iOS writes a line break for Return, in the place of what is selected. In a field with one
    /// line Return takes nothing away. Breaks that were pasted become spaces. `nil` without a break. The start of the name
    /// with a break behind it, pasted over the whole name, counts as Return: the text looks the same.
    static func inOneParagraph(_ new: String, after old: String) -> (name: String, isReturn: Bool)? {
        guard let place = new.firstIndex(where: \.isNewline) else { return nil }
        let (before, behind) = (new[..<place], new[new.index(after: place)...])
        let isReturn = !old.contains(where: \.isNewline) && before.count + behind.count <= old.count
            && old.hasPrefix(before) && old.hasSuffix(behind)
        return (isReturn ? old : new.split(whereSeparator: \.isNewline).joined(separator: " "), isReturn)
    }
}
