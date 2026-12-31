@testable import AppDesignSystem
import SwiftUI

/// Temporary: how a switch and a choice in rows of our own are read once, as iOS reads its own.
struct ReadTrial: View {
    @State private var isOn = true
    @State private var day = "週六"

    var body: some View {
        List {
            ForEach([0, 3, 4, 5, 6], id: \.self) { way in
                Toggle(isOn: $isOn) {
                    Text("通知\(way)")
                    Text("前一天")
                }
                .toggleStyle(ToggleTrial(way: way))
                .listRowInsets(EdgeInsets())
                Toggle("靜音\(way)", systemImage: "camera.aperture", isOn: $isOn)
                    .toggleStyle(ToggleTrial(way: way))
                    .listRowInsets(EdgeInsets())
                Picker("場次\(way)", selection: $day) {
                    Text("週六").tag("週六")
                    Text("週日").tag("週日")
                }
                .labeledContentStyle(ValueTrial(way: way))
                .listRowInsets(EdgeInsets())
                LabeledContent("地點\(way)", value: "東館").labeledContentStyle(ValueTrial(way: way))
                    .listRowInsets(EdgeInsets())
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 20)
    }
}

private struct ToggleTrial: ToggleStyle {
    let way: Int

    func makeBody(configuration: Configuration) -> some View {
        let label = RowTexts(content: configuration.label)
        let toggle = Toggle(configuration).labelsHidden()
        switch way {
        case 0: Toggle(configuration)
        case 1: RowStack { label; toggle.rowPart(.toggle) }.accessibilityElement(children: .combine)
        case 2:
            RowStack { label; toggle.accessibilityLabel(Text(verbatim: "")).rowPart(.toggle) }
                .accessibilityElement(children: .combine)
        case 3:
            RowStack { label; toggle.rowPart(.toggle) }
                .accessibilityElement(children: .combine)
                .accessibilityLabel { _ in configuration.label }
        case 4:
            RowStack { label.accessibilityHidden(true); toggle.rowPart(.toggle) }
                .accessibilityElement(children: .combine)
        case 6:
            RowStack { label; toggle.rowPart(.toggle) }
                .accessibilityElement(children: .combine)
                .accessibilityLabel { _ in label }
        default:
            RowStack { label; toggle.rowPart(.toggle) }.accessibilityRepresentation { Toggle(configuration) }
        }
    }
}

private struct ValueTrial: LabeledContentStyle {
    let way: Int

    func makeBody(configuration: Configuration) -> some View {
        let label = RowTexts(content: configuration.label)
        let value = configuration.content.foregroundStyle(RowStyle.value)
        switch way {
        case 0: LabeledContent(configuration)
        case 1: RowStack { label; value.rowPart(.value) }.accessibilityElement(children: .combine)
        case 2:
            RowStack { label; value.accessibilityElement(children: .combine).rowPart(.value) }
                .accessibilityElement(children: .combine)
        case 3:
            RowStack { label; value.rowPart(.value) }
                .accessibilityElement(children: .combine)
                .accessibilityLabel { _ in
                    configuration.label
                    configuration.content
                }
        case 4:
            RowStack { label; value.accessibilityElement(children: .contain).rowPart(.value) }
                .accessibilityElement(children: .combine)
        case 6:
            RowStack { label.accessibilityHidden(true); value.rowPart(.value) }
                .accessibilityElement(children: .combine)
        default:
            RowStack { label; value.rowPart(.value) }
                .accessibilityRepresentation { LabeledContent(configuration) }
        }
    }
}
