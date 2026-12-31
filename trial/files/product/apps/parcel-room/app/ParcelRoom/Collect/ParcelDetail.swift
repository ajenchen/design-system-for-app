import AppDesignSystem
import SwiftUI

/// One parcel: what it is, where it is, what happened to it, and handing it over.
struct ParcelDetail: View {
    let store: ParcelStore
    let parcel: Parcel
    let role: Role

    @State private var note: String
    @State private var showsPickup = false
    @FocusState private var isWriting: Bool

    init(store: ParcelStore, parcel: Parcel, role: Role) {
        self.store = store
        self.parcel = parcel
        self.role = role
        _note = State(initialValue: parcel.note)
    }

    private var excess: Int { note.count - Shared.data.noteLimit }

    var body: some View {
        List {
            ItemHeader(parcel.name, subtitle: parcel.carrier) {
                Avatar(.symbol("shippingbox"), shape: .thing, size: .header)
            } actions: {
                if role != .resident, parcel.status == "waiting" {
                    Button("簽收") { showsPickup = true }
                        .buttonStyle(.borderedProminent)
                }
            }
            Section {
                ContentStateRow(.empty(Shared.data.words.noPhoto, systemImage: "photo"))
            }
            Section {
                LabeledContent("狀態") { Text(parcel.state.label) }
                LabeledContent("包裹單號") { Text(parcel.trackingNo).textSelection(.enabled) }
                LabeledContent("住戶", value: parcel.resident)
                LabeledContent("戶號", value: parcel.flat)
                LabeledContent("配送業者", value: parcel.carrier)
                LabeledContent("到件時間", value: parcel.arrived.dayText(.numeric, withTime: true))
                LabeledContent("貨架", value: parcel.shelf)
                LabeledContent("尺寸") { Text(parcel.isLarge ? "大型包裹" : "一般包裹") }
                LabeledContent("最近提醒", value: parcel.lastReminded?.dayText(.numeric, withTime: true) ?? "尚未提醒")
            }
            if role != .resident {
                Section {
                    TextField("櫃台備註", text: $note, prompt: Text(Shared.data.words.noteExample), axis: .vertical)
                        .focused($isWriting)
                        .accessibilityLabel("櫃台備註")
                        .fieldError(excess > 0 ? "備註太長，請刪掉\(excess)個字元。" : nil)
                } header: {
                    Text("櫃台備註")
                } footer: {
                    Text(Shared.data.words.noteHidden)
                }
            }
            Section("處理紀錄") {
                ForEach(parcel.history.reversed()) { entry in
                    ItemRow(entry.text, subtitle: entry.date.dayText(.numeric, withTime: true))
                }
            }
            .rows(.fromTop)
        }
        .navigationTitle(parcel.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isWriting {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", systemImage: "checkmark", role: .confirm) { isWriting = false }
                }
            }
        }
        // Saved as it is written, as notes are on iOS: there is no button to save.
        .onChange(of: isWriting) { if !isWriting { save() } }
        .onDisappear(perform: save)
        .sheet(isPresented: $showsPickup) {
            PickupSheet(store: store, parcel: parcel).specSurface()
        }
    }

    private func save() {
        if excess <= 0 { store.save(note: note, of: parcel.id) }
    }
}
