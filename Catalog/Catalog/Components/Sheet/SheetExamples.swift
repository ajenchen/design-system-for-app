import AppDesignSystem
import SpecRecorder
import SwiftUI

enum SheetExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "form": Behind { BookingForm() }
        case "next-page": Behind { SharedBookingForm() }
        case "popover": BesideItsButton { SizedHours(canClose: $0) }
        case "popover-ios": BesideItsButton { RoomHours(canClose: $0) }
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
    @State private var purpose = ""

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

/// What there is more to choose is the next page of the same sheet. Pulling it down there asks as well.
private struct SharedBookingForm: View {
    private enum Page { case people }

    private static let start = [Volunteers.all[1]]

    @Environment(\.dismiss) private var dismiss
    @State private var people = SharedBookingForm.start

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("取件日", value: SampleData.day(2))
                NavigationLink(value: Page.people) {
                    LabeledContent(
                        "一起借的人", value: people.isEmpty ? "未設定" : people.map(\.name).formatted(.list(type: .and))
                    )
                }
            }
            .navigationTitle("借用投影機")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Page.self) { _ in
                PeoplePicker(Volunteers.all, selection: $people, isEnabled: { $0.id != Volunteers.gone })
                    .navigationTitle("一起借的人")
            }
            .sheetCancelButton(hasChanges: people != Self.start, question: "確定要捨棄這次借用嗎？")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("確認借用", systemImage: "checkmark", role: .confirm) { dismiss() }
                }
            }
        }
    }
}

/// A few words about the page: beside their button on a wide screen. On a narrow one iOS makes a sheet of them, and on a low
/// one, as a large iPhone on its side, a page that fills the screen. Only those need a button to close them.
private struct BesideItsButton<Content: View>: View {
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height
    @State private var isShown = false
    @ViewBuilder let card: (_ canClose: Bool) -> Content

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
                .toolbar {
                    Button("開放時間", systemImage: "clock") { isShown = true }
                        .popover(isPresented: $isShown) {
                            card(width == .compact || height == .compact).specSurface()
                        }
                }
        }
    }
}

/// As high as its list. The title, the rows and what iOS leaves around them differ between an iPad and an iPhone Duo.
private struct SizedHours: View {
    let canClose: Bool
    /// More than it needs, until the list has put its rows.
    @State private var height: CGFloat = 400

    var body: some View {
        RoomHours(canClose: canClose) { height = $0 }.frame(idealWidth: 320, idealHeight: height)
    }
}

private struct RoomHours: View {
    @Environment(\.dismiss) private var dismiss
    let canClose: Bool
    var onHeightChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        NavigationStack {
            List {
                LabeledContent("週一到週五", value: "9:00–18:00")
                LabeledContent("週六", value: "10:00–16:00")
                LabeledContent("週日", value: "休息")
            }
            .onScrollGeometryChange(for: CGFloat.self) {
                $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom
            } action: { onHeightChange($1) }
            .navigationTitle("器材室")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if canClose {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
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
