import AppDesignSystem
import SwiftUI

// 「直接改，還是按「編輯」」: the two ways of changing the one thing that a page is about.

/// A task is changed often, a little at a time: every row changes itself, and the note is written where it stands.
struct EditedInPlace: View {
    @State private var note = "充電器在櫃子的第二層，還的時候順便檢查線有沒有壞。"
    @State private var state = "進行中"
    @State private var due = SampleData.today
    @State private var isUrgent = false
    @FocusState private var isWriting: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("附註", text: $note, prompt: Text("加入附註"), axis: .vertical)
                        .accessibilityLabel("附註")
                        .focused($isWriting)
                        .staysInSight()
                }
                Section {
                    Picker("狀態", selection: $state) {
                        ForEach(["還沒開始", "進行中", "完成"], id: \.self, content: Text.init)
                    }
                    DatePickerRow("期限", selection: $due, displayedComponents: .date)
                    Toggle("緊急", isOn: $isUrgent)
                }
            }
            .navigationTitle("檢查投影機")
            // The page of one thing: `settings-general`.
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if isWriting {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成", systemImage: "checkmark", role: .confirm) { isWriting = false }
                    }
                }
            }
            .task { isWriting = true }
        }
    }
}

/// A booking is read many times and seldom changed, and then all of it at once.
struct EditedAsAWhole: View {
    fileprivate struct Booking: Equatable {
        var title = "星空觀察社聚會"
        var start = SampleData.today.addingTimeInterval(8 * 86400 + 10 * 3600)
        var place = SampleData.places[2]
        var note = "會用到投影機和延長線。"
    }

    @State private var booking = Booking()
    @State private var isEditing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("時間", value: booking.start.formatted(date: .long, time: .shortened))
                    LabeledContent("地點", value: booking.place.name)
                }
                Section("附註") { Text(booking.note) }
            }
            .navigationTitle(booking.title)
            .navigationBarTitleDisplayMode(.inline)
            // Only words, as in Calendar: calendar-event.
            .toolbar { Button("編輯") { isEditing = true } }
        }
        .sheet(isPresented: $isEditing) { BookingForm(booking: $booking) }
    }
}

private struct BookingForm: View {
    @Binding var booking: EditedAsAWhole.Booking

    @State private var draft: EditedAsAWhole.Booking
    @Environment(\.dismiss) private var dismiss

    init(booking: Binding<EditedAsAWhole.Booking>) {
        _booking = booking
        _draft = State(initialValue: booking.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextFieldRow("名稱", text: $draft.title, prompt: "必填")
                    DatePickerRow("時間", selection: $draft.start)
                    Picker("地點", selection: $draft.place) {
                        ForEach(SampleData.places) { Text($0.name).tag($0) }
                    }
                }
                Section("附註") {
                    TextField("附註", text: $draft.note, prompt: Text("選填"), axis: .vertical)
                        .accessibilityLabel("附註")
                        .staysInSight()
                }
            }
            .navigationTitle("編輯預約")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: draft != booking)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", systemImage: "checkmark", role: .confirm) {
                        booking = draft
                        dismiss()
                    }
                    .disabled(draft.title.isEmpty)
                }
            }
        }
    }
}
