import AppDesignSystem
import SpecRecorder
import SwiftUI

enum SheetExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "form": Behind { BookingForm(purpose: "") }
        case "unsaved": Behind { BookingForm(purpose: "拍攝社區小旅行") }
        case "pulled-ios": Behind { AskingForm() }
        default: MissingExample(id: id)
        }
    }
}

/// The list the sheet was opened from.
private struct Behind<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var isShown = true

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
        }
        .sheet(isPresented: $isShown) {
            content().specSurface()
        }
    }
}

private struct BookingForm: View {
    @Environment(\.dismiss) private var dismiss
    @State private var start = SampleData.today
    @State private var days = 3
    @State private var purpose: String

    init(purpose: String) {
        _purpose = State(initialValue: purpose)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePickerRow("取件日", selection: $start, displayedComponents: .date)
                    Stepper("借\(days)天", value: $days, in: 1...7)
                } footer: {
                    Text("最多可以借7天。")
                }
                Section("用途") {
                    TextField("用途", text: $purpose, prompt: Text("選填"), axis: .vertical)
                        .accessibilityLabel("用途")
                        .staysInSight()
                }
            }
            .navigationTitle("借用三腳架")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(
                hasChanges: start != SampleData.today || days != 3 || !purpose.isEmpty,
                question: "確定要捨棄這次借用嗎？"
            )
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("確認借用", systemImage: "checkmark", role: .confirm) { dismiss() }
                }
            }
        }
    }
}

/// Only iOS: its question about something that goes, with a purpose filled in.
private struct AskingForm: View {
    @State private var purpose = "拍攝社區小旅行"

    var body: some View {
        NavigationStack {
            if #available(iOS 27, *) {
                form.dismissalConfirmationDialog("確定要捨棄這次借用嗎？", shouldPresent: !purpose.isEmpty) {
                    Button("捨棄所作更動", role: .destructive) {}
                }
            } else {
                form
            }
        }
    }

    private var form: some View {
        Form { TextField("用途", text: $purpose).accessibilityLabel("用途") }
            .navigationTitle("借用三腳架")
            .navigationBarTitleDisplayMode(.inline)
    }
}
