import AppDesignSystem
import SpecRecorder
import SwiftUI

/// One piece of equipment: where to get it, for how long, and the button to borrow it, to give it back, or to cancel it
/// while it is only booked.
struct EquipmentDetail: View {
    struct Loan {
        let startDate: Date
        let dueDate: Date
        let purpose: String
    }

    let item: Equipment
    /// Whether the person waits for it, where somebody else has it. Without it, what is lent out is their own loan.
    var isQueued: Binding<Bool>?
    let update: (LoanStatus, Loan?) -> Void
    /// As soon as somebody does something with it. A list beside the page may have opened it by itself.
    var begin: () -> Void = {}

    @State private var showsForm = false
    @State private var asksToCancel = false
    @State private var undos = Undos()

    private var loan: Loan? {
        guard let startDate = item.startDate, let dueDate = item.dueDate else { return nil }
        return Loan(startDate: startDate, dueDate: dueDate, purpose: item.purpose)
    }

    var body: some View {
        List {
            ItemHeader(item.name, subtitle: "一次最多借\(item.longestLoan)天") {
                Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing, size: .header)
            } actions: {
                if item.isBooked { cancelButton } else { mainButton.buttonStyle(.borderedProminent) }
            }
            Section {
                LabeledContent("狀態", value: item.statusText)
                LabeledContent("取件地點", value: item.place.name)
                LabeledContent("開放時間", value: item.place.hours)
            } footer: {
                if item.status == .repair { Text("修好以後才能借。") }
            }
            if let loan {
                Section("這次借用") {
                    LabeledContent("取件日", value: loan.startDate.dayText(today: SampleData.today))
                    LabeledContent("歸還日", value: loan.dueDate.dayText(today: SampleData.today))
                    LabeledContent("用途", value: loan.purpose.isEmpty ? "未設定" : loan.purpose)
                }
                // Somebody writes the purpose, and it stands nowhere else in full.
                .rows(.fromTop)
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .undoButton($undos)
        .sheet(isPresented: $showsForm) {
            LoanForm(item: item) { new in
                // Taking back that the one before was returned would overwrite this one.
                undos = Undos()
                update(.onLoan, new)
            }
            .specSurface()
        }
    }

    @ViewBuilder private var mainButton: some View {
        if item.status == .onLoan, let isQueued {
            QueueButton(isQueued: isQueued)
        } else if item.status == .onLoan {
            Button("歸還", action: giveBack)
        } else {
            Button("借用") {
                begin()
                showsForm = true
            }
            .disabled(item.status == .repair)
        }
    }

    private func giveBack() {
        begin()
        undos.run("歸還") {
            let before = loan
            update(.available, nil)
            return { update(.onLoan, before) }
        }
    }

    /// It asks, because somebody else can take the days as soon as they are free. And it is not filled: Alert.spec.md,
    /// ItemHeader.spec.md.
    private var cancelButton: some View {
        Button("取消預約", role: .destructive) {
            begin()
            asksToCancel = true
        }
        .buttonStyle(.bordered)
        .confirmationDialog("要取消這筆預約嗎？", isPresented: $asksToCancel, titleVisibility: .visible) {
            Button("取消預約", role: .destructive) { update(.available, nil) }
        }
    }
}

extension EquipmentDetail {
    /// - Parameter list: Where its row stands, so that what is done on the page shows there too.
    init(
        item: Equipment, in list: Binding<[Equipment]>, isQueued: Binding<Bool>? = nil,
        begin: @escaping () -> Void = {}
    ) {
        // A page that was pushed still has the thing as it was when somebody tapped its row.
        let now = list.wrappedValue.first { $0.id == item.id } ?? item
        self.init(item: now, isQueued: isQueued, update: { status, loan in
            guard let index = list.wrappedValue.firstIndex(where: { $0.id == item.id }) else { return }
            var new = list.wrappedValue[index]
            new.status = status
            new.startDate = loan?.startDate
            new.dueDate = loan?.dueDate
            new.purpose = loan?.purpose ?? ""
            list.wrappedValue[index] = new
        }, begin: begin)
    }
}

/// A list of equipment, and beside it the page of the one that is open.
struct EquipmentBesideList<Rows: View>: View {
    @ViewBuilder let list: ([Equipment], Binding<Equipment.ID?>) -> Rows
    @State private var equipment = SampleData.equipment
    @State private var open: Equipment.ID?
    /// What opened by itself beside the list, until somebody taps a row or begins something on its page.
    @State private var unasked: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            list(equipment, Binding { open } set: { open = $0; unasked = nil })
                .navigationTitle("器材")
        } detail: {
            if let item = equipment.first(where: { $0.id == open }) {
                EquipmentDetail(item: item, in: $equipment, begin: { unasked = nil }).id(open)
            } else {
                NoSelection("未選取器材")
            }
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list: what
        // nobody has asked for closes there.
        .onChange(of: width, initial: true) {
            if width == .regular, open == nil {
                unasked = equipment.first?.id
                open = unasked
            } else if width == .compact, open == unasked {
                open = nil
            }
        }
    }
}

/// Waits for something that somebody else has, or no longer.
struct QueueButton: View {
    @Binding var isQueued: Bool

    var body: some View {
        Button(isQueued ? "取消候補" : "候補", systemImage: "person.badge.clock") { isQueued.toggle() }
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
            .sheetCancelButton(hasChanges: draft != Draft(), question: "確定要捨棄這次借用嗎？")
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
