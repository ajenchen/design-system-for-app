import AppDesignSystem
import SwiftUI

/// Hands a parcel over after the last three digits of the phone of that flat.
struct PickupSheet: View {
    let store: ParcelStore
    let parcel: Parcel

    @State private var tail = ""
    @State private var error: String?
    @FocusState private var isWriting: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("住戶", value: parcel.name)
                    LabeledContent("貨架", value: parcel.shelf)
                    LabeledContent("配送業者", value: parcel.carrier)
                }
                Section {
                    TextFieldRow("電話末三碼", text: $tail, prompt: "必填")
                        .focused($isWriting)
                        .keyboardType(.numberPad)
                        .fieldError(error)
                } footer: {
                    Text(Shared.data.words.tailHint)
                    if tail.isEmpty { Text("還缺電話末三碼，填好才能簽收。") }
                }
            }
            .navigationTitle("簽收包裹")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: !tail.isEmpty, question: "確定要捨棄這次簽收嗎？")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("確認簽收", systemImage: "checkmark", role: .confirm, action: confirm)
                        .disabled(tail.isEmpty)
                }
            }
            .onChange(of: isWriting) { if !isWriting, !tail.isEmpty { error = fault } }
            .task { isWriting = true }
        }
    }

    private var fault: String? {
        let shared = Shared.data
        if tail.range(of: shared.patterns.phoneTail, options: .regularExpression) == nil { return shared.words.badTail }
        return tail == shared.flats[parcel.flat]?.phoneTail ? nil : shared.words.wrongTail
    }

    private func confirm() {
        error = fault
        guard error == nil else {
            isWriting = true
            return
        }
        store.collect(parcel.id)
        dismiss()
    }
}
