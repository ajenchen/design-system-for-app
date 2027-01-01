import AppDesignSystem
import SwiftUI

// Only a trial. Who says the name of a field when it stands above it: in a Stepper, in a row of its own, and in iOS.

struct TrialNames: View {
    enum Way { case ours, wide, layout }

    let way: Way
    @State private var copies = 120
    @State private var seats: Int? = 120
    @State private var system: Int? = 120
    @State private var area: Int? = 1_234_567_890
    @State private var isLargest = false

    init(way: Way) { self.way = way }

    var body: some View {
        Form {
            Stepper(value: $copies, in: 1...500) { row("傳單", Binding($copies)) }
            row("名額", $seats)
            LabeledContent("系統") { TextField("系統", value: $system, format: .number).keyboardType(.numberPad) }
            row("需要遮雨棚的戶外場地面積和草地", $area)
        }
        .toolbar { Button("換字級") { isLargest.toggle() } }
        .dynamicTypeSize(isLargest ? .accessibility5 : .large)
    }

    @ViewBuilder
    private func row(_ title: String, _ value: Binding<Int?>) -> some View {
        switch way {
        case .ours: NumberFieldRow(title, value: value)
        case .wide: WideRow(title: title, value: value)
        case .layout: LayoutRow(title: title, value: value)
        }
    }
}

/// iOS puts the name above a field that has no room beside it. Does it do so in a Stepper too?
private struct WideRow: View {
    let title: String
    @Binding var value: Int?
    @Environment(\.dynamicTypeSize.isAccessibilitySize) private var isStacked

    var body: some View {
        LabeledContent(title) {
            TextField(title, value: $value, format: .number)
                .keyboardType(.numberPad)
                .frame(idealWidth: isStacked ? 1000 : nil)
        }
        .labeledContentStyle(.automatic)
    }
}

/// No second `LabeledContent` inside, so the field has its name from the one around it.
private struct LayoutRow: View {
    let title: String
    @Binding var value: Int?
    @Environment(\.dynamicTypeSize.isAccessibilitySize) private var isStacked

    var body: some View {
        LabeledContent(title) {
            TextField(title, value: $value, format: .number).keyboardType(.numberPad)
        }
        .labeledContentStyle(BesideOrAbove(isStacked: isStacked))
    }
}

private struct BesideOrAbove: LabeledContentStyle {
    let isStacked: Bool

    func makeBody(configuration: Configuration) -> some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            configuration.label
            configuration.content
        }
    }
}
