import SwiftUI

/// A link that somebody is adding or changing.
struct LinkDraft: Identifiable {
    let id = UUID()
    /// Where it stands in the text.
    let words: NSRange
    /// What stands there.
    let written: String
    var address: String
    var name: String

    init(words: NSRange, address: String = "", name: String) {
        self.words = words
        self.address = address
        self.name = name
        written = name
    }

    var url: URL? { Self.url(written: address) }

    /// An address as somebody writes it, with `https://` when nothing like that is in front. 「example.com:8080」 and
    /// 「example.com/Help:Rules」 have a colon too.
    static func url(written address: String) -> URL? {
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else { return nil }
        let start = #/[a-z][a-z0-9+.\-]*:\/\/|[a-z][a-z0-9+\-]*:(?!\d)|(tel|sms|facetime|facetime-audio):/#
        let isWhole = address.prefixMatch(of: start.ignoresCase()) != nil
        return URL(string: isWhole ? address : "https://" + address)
    }
}

/// Asks for a link as Notes does. Rules: RichText.spec.md.
struct LinkSheet: View {
    private let start: LinkDraft
    private let done: (LinkDraft) -> Void

    @State private var draft: LinkDraft
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(_ start: LinkDraft, done: @escaping (LinkDraft) -> Void) {
        self.start = start
        self.done = done
        _draft = State(initialValue: start)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(word("連結至", in: "RichText")) {
                    TextField(word("連結至", in: "RichText"), text: $draft.address, prompt: Text(verbatim: "example.com"))
                        .accessibilityLabel(word("連結至", in: "RichText"))
                        .clearButton()
                        .focused($isFocused)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section(word("名稱", in: "RichText")) {
                    TextField(
                        word("名稱", in: "RichText"), text: $draft.name, prompt: Text(word("選填", in: "RichText"))
                    )
                    .accessibilityLabel(word("名稱", in: "RichText"))
                    .clearButton()
                }
            }
            .navigationTitle(
                start.address.isEmpty ? word("加入連結", in: "RichText") : word("編輯連結", in: "RichText")
            )
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: draft.address != start.address || draft.name != start.name)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(word("完成"), systemImage: "checkmark", role: .confirm) {
                        done(draft)
                        dismiss()
                    }
                    .disabled(draft.url == nil)
                }
            }
            .task { isFocused = true }
        }
    }
}
