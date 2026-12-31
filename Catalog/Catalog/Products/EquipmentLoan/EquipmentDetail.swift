import AppDesignSystem
import SpecRecorder
import SwiftUI

/// One piece of equipment: where to get it, for how long, and the button to borrow it or to give it back.
struct EquipmentDetail: View {
    struct Loan {
        let startDate: Date
        let dueDate: Date
        let purpose: String
    }

    let item: Equipment
    let update: (LoanStatus, Loan?) -> Void

    @State private var showsForm = false

    var body: some View {
        List {
            ItemHeader(item.name, subtitle: "一次最多借\(item.longestLoan)天") {
                Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing, size: .header)
            } actions: {
                Group {
                    if item.status == .onLoan {
                        Button("歸還") { update(.available, nil) }
                    } else {
                        Button("借用") { showsForm = true }
                            .disabled(item.status == .repair)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            Section {
                LabeledContent("狀態", value: item.status.rawValue)
                LabeledContent("取件地點", value: item.place.name)
                LabeledContent("開放時間", value: item.place.hours)
            } footer: {
                if item.status == .repair { Text("修好以後才能借。") }
            }
            if let startDate = item.startDate, let dueDate = item.dueDate {
                Section("這次借用") {
                    LabeledContent("取件日", value: startDate, format: .dateTime.year().month().day())
                    LabeledContent("歸還日", value: dueDate, format: .dateTime.year().month().day())
                    LabeledContent("用途", value: item.purpose.isEmpty ? "未設定" : item.purpose)
                }
                // Somebody writes the purpose, and it stands nowhere else in full.
                .rows(.fromTop)
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsForm) {
            LoanForm(item: item) { update(.onLoan, $0) }.specSurface()
        }
    }
}

private struct LoanForm: View {
    private struct Draft: Equatable {
        var start = SampleData.today
        var days = 3
        var purpose = ""

        var dueDate: Date { Calendar.current.date(byAdding: .day, value: days, to: start) ?? start }
    }

    let item: Equipment
    let confirm: (EquipmentDetail.Loan) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = Draft()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePickerRow(
                        "取件日", selection: $draft.start, in: SampleData.today..., displayedComponents: .date
                    )
                    Stepper("借\(draft.days)天", value: $draft.days, in: 1...item.longestLoan)
                    LabeledContent("歸還日", value: draft.dueDate, format: .dateTime.year().month().day())
                } footer: {
                    Text("最多可以借\(item.longestLoan)天。")
                }
                Section {
                    TextFieldRow("用途", text: $draft.purpose, prompt: "選填")
                }
            }
            .navigationTitle("借用\(item.name)")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: draft != Draft(), question: "確定要捨棄新的預約嗎？")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("確認借用", systemImage: "checkmark", role: .confirm) {
                        confirm(.init(startDate: draft.start, dueDate: draft.dueDate, purpose: draft.purpose))
                        dismiss()
                    }
                }
            }
        }
    }
}
