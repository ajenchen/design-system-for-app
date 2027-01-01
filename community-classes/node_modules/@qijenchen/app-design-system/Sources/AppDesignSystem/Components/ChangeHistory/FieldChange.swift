import SwiftUI

/// What happened to one field, for a `ChangeRow` to say it.
public struct FieldChange {
    let sentences: [String]

    /// `nil` when there was no value before, or when there is none now.
    public init(_ field: String, from before: String?, to after: String?) {
        let (before, after) = (before ?? word("未設定"), after ?? word("未設定"))
        sentences = [word("將\(field)從「\(before)」改為「\(after)」", in: "ChangeHistory")]
    }

    /// For a field with several people or tags, where only the difference matters.
    public init(_ field: String, added: [String] = [], removed: [String] = []) {
        var sentences: [String] = []
        if !added.isEmpty {
            let names = added.formatted(.list(type: .and))
            sentences.append(word("將\(names)加入\(field)", in: "ChangeHistory"))
        }
        if !removed.isEmpty {
            let names = removed.formatted(.list(type: .and))
            sentences.append(word("將\(names)從\(field)中移除", in: "ChangeHistory"))
        }
        self.sentences = sentences
    }
}
