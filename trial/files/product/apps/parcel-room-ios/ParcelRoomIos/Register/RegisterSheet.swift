import AppDesignSystem
import SwiftUI

/// A parcel that has just arrived.
struct RegisterSheet: View {
    private enum Field: Hashable { case trackingNo, shelf }

    private struct Draft: Equatable {
        var flat: String?
        var carrier: String?
        var trackingNo = ""
        var shelf = ""
        var isLarge = false
    }

    let store: ParcelStore

    @State private var draft = Draft()
    @State private var errors: [Field: String] = [:]
    @FocusState private var focus: Field?
    @Environment(\.dismiss) private var dismiss

    private var shared: Shared { .data }
    private var shelf: String { draft.shelf.trimmingCharacters(in: .whitespaces).uppercased() }

    private var missing: [String] {
        [
            draft.flat == nil ? "戶號" : nil, draft.carrier == nil ? "配送業者" : nil,
            draft.trackingNo.isEmpty ? "包裹單號" : nil, draft.shelf.isEmpty ? "貨架" : nil,
        ].compactMap { $0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("戶號", selection: $draft.flat) {
                        Text("未設定").tag(String?.none)
                        ForEach(shared.flats.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, id: \.self) {
                            Text($0).tag(Optional($0))
                        }
                    }
                    .pickerStyle(.navigationLink)
                    if let flat = draft.flat {
                        LabeledContent("住戶", value: shared.flats[flat]?.name ?? "")
                    }
                    Picker("配送業者", selection: $draft.carrier) {
                        Text("未設定").tag(String?.none)
                        ForEach(shared.carriers, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    TextFieldRow("包裹單號", text: $draft.trackingNo, prompt: "10到14位數字")
                        .focused($focus, equals: .trackingNo)
                        .keyboardType(.numberPad)
                        .fieldError(errors[.trackingNo])
                }
                Section {
                    Toggle(shared.words.large, isOn: $draft.isLarge)
                    TextFieldRow("貨架", text: $draft.shelf, prompt: draft.isLarge ? "F-3" : "B-12")
                        .focused($focus, equals: .shelf)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .fieldError(errors[.shelf])
                } footer: {
                    if !missing.isEmpty { Text("還缺\(missing.formatted(.list(type: .and)))，填好才能登記。") }
                }
            }
            .navigationTitle("登記到件")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: draft != Draft(), question: "確定要捨棄新的包裹嗎？")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("登記", systemImage: "checkmark", role: .confirm, action: register)
                        .disabled(!missing.isEmpty)
                }
            }
            // Looked at when the field is left.
            .onChange(of: focus) { old, _ in
                if let old { errors[old] = fault(old) }
            }
            .onChange(of: draft.isLarge) {
                if !draft.shelf.isEmpty { errors[.shelf] = fault(.shelf) }
            }
        }
    }

    private func fault(_ field: Field) -> String? {
        switch field {
        case .trackingNo:
            guard !draft.trackingNo.isEmpty else { return nil }
            return matches(draft.trackingNo, shared.patterns.trackingNo) ? nil : shared.words.badTrackingNo
        case .shelf:
            guard !draft.shelf.isEmpty else { return nil }
            if !matches(shelf, shared.patterns.shelf) { return shared.words.badShelf }
            return draft.isLarge && !shelf.hasPrefix(shared.patterns.largeShelfPrefix) ? shared.words.largeShelf : nil
        }
    }

    private func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    private func register() {
        for field in [Field.trackingNo, .shelf] { errors[field] = fault(field) }
        if let wrong = [Field.trackingNo, .shelf].first(where: { errors[$0] != nil }) {
            focus = wrong
            return
        }
        guard let flat = draft.flat, let carrier = draft.carrier else { return }
        store.register(flat: flat, carrier: carrier, trackingNo: draft.trackingNo, shelf: shelf, isLarge: draft.isLarge)
        dismiss()
    }
}
