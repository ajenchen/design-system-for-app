import AppDesignSystem
import SwiftUI
import TipKit

enum TipExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "inline": InlineTip()
        case "popover": PopoverTip()
        case let trial where trial.hasPrefix("trial-"): TipTrial(way: trial)
        default: MissingExample(id: id)
        }
    }
}

/// An app does this once, in the `init` of its `App`, with `.daily`. Here every example shows its own tip at once.
enum TipStore {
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

struct FilterTip: Tip {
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
                TipView(tip) { _ in tip.invalidate(reason: .actionPerformed) }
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
            Section("可借用") {
                ForEach(SampleData.equipment.filter { $0.status == .available }) { EquipmentRow(item: $0) }
            }
        }
    }
}
