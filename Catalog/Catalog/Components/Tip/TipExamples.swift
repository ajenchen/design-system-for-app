import AppDesignSystem
import SwiftUI
import TipKit

enum TipExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "inline": InlineTip()
        case "inline-own-card": InlineTipWithOwnCard()
        case "popover": PopoverTip()
        case "title-bar": TitleBarTip()
        default: MissingExample(id: id)
        }
    }
}

/// An app does this once, in the `init` of its `App`, with `.daily`. Here every example shows its own tip at once.
private enum TipStore {
    static let isReady: Bool = (try? Tips.configure([.displayFrequency(.immediate)])) != nil
}

private struct ReminderTip: Tip {
    // A new tip every time, so that the example always shows it. An app leaves `id` out and the tip stays closed.
    let id = UUID().uuidString

    var title: Text { Text("到期前收到提醒") }
    var message: Text? { Text("器材到期的前一天通知你，不用自己記日期。") }
    var image: Image? { Image(systemName: "bell.fill") }
    var actions: [Action] { Action(id: "turn-on", title: "開啟提醒") }
}

private struct FilterTip: Tip {
    let id = UUID().uuidString

    var title: Text { Text("只看附近的器材") }
    var message: Text? { Text("選好取件地點，下次打開還會記得。") }
}

private struct InlineTip: View {
    @State private var tip = ReminderTip()

    init() { _ = TipStore.isReady }

    var body: some View {
        List {
            Section {
                // The list draws the card. In light the tip itself has the grey of the page: “use the grouped background
                // colors … when you have a grouped table view”,
                // https://developer.apple.com/design/human-interface-guidelines/color
                TipView(tip) { _ in tip.invalidate(reason: .actionPerformed) }
                    .tipBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            Section("借用中") {
                ForEach(SampleData.onLoan("projector", "tripod", "microphone")) { EquipmentRow(item: $0) }
            }
        }
    }
}

/// Temporary: the other way to the same ground, the card of the tip in the colour of the list.
private struct InlineTipWithOwnCard: View {
    @State private var tip = ReminderTip()

    init() { _ = TipStore.isReady }

    var body: some View {
        List {
            Section {
                TipView(tip) { _ in tip.invalidate(reason: .actionPerformed) }
                    .tipBackground(Color(.secondarySystemGroupedBackground))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section("借用中") {
                ForEach(SampleData.onLoan("projector", "tripod", "microphone")) { EquipmentRow(item: $0) }
            }
        }
    }
}

private struct PopoverTip: View {
    @State private var tip = FilterTip()

    init() { _ = TipStore.isReady }

    var body: some View {
        List {
            Section {
                Button("選取件地點", systemImage: "mappin.and.ellipse") { tip.invalidate(reason: .actionPerformed) }
                    .popoverTip(tip)
            }
            AvailableEquipment()
        }
    }
}

private struct TitleBarTip: View {
    @State private var tip = FilterTip()

    init() { _ = TipStore.isReady }

    var body: some View {
        List { AvailableEquipment() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // With `Button(_:systemImage:)` iOS 27.3 shows no tip here.
                    Button { tip.invalidate(reason: .actionPerformed) } label: { Image(systemName: "mappin.and.ellipse") }
                        .accessibilityLabel("選取件地點")
                        .popoverTip(tip)
                }
            }
    }
}

private struct AvailableEquipment: View {
    var body: some View {
        Section("可借用") {
            ForEach(SampleData.equipment.filter { $0.status == .available }) { EquipmentRow(item: $0) }
        }
    }
}
