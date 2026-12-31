import AppDesignSystem
import SwiftUI
import TipKit

enum TipExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "inline": InlineTip()
        case "popover": PopoverTip()
        case "always": AlwaysAvailableHelp()
        case "trial-toolbar": ToolbarTip(way: 0)
        case "trial-toolbar-label": ToolbarTip(way: 1)
        case "trial-toolbar-words": ToolbarTip(way: 2)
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
                TipView(tip) { _ in tip.invalidate(reason: .actionPerformed) }
            }
            Section("借用中") {
                ForEach(SampleData.equipment.prefix(4)) { EquipmentRow(item: $0) }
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
                ForEach(SampleData.equipment.prefix(5)) { EquipmentRow(item: $0) }
            }
        }
    }
}

private struct AlwaysAvailableHelp: View {
    @State private var remindsMe = true

    var body: some View {
        Form {
            Section {
                Toggle("到期前提醒我", isOn: $remindsMe)
            } footer: {
                Text("到期的前一天早上9:00通知。")
            }
            Section {
                LabeledContent("押金", value: "500元")
            } footer: {
                Text("歸還時櫃台檢查過沒有損壞，當場退還。逾期每天扣50元。")
            }
        }
    }
}

/// Temporary: a tip on a button in the title bar, with nothing of ours: on the button, on what is in it, on words.
private struct ToolbarTip: View {
    let way: Int
    @State private var tip = FilterTip()

    init(way: Int) {
        self.way = way
        _ = TipStore.isReady
    }

    var body: some View {
        List { ForEach(SampleData.equipment.prefix(5)) { Text($0.name) } }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    switch way {
                    case 0: Button("選取件地點", systemImage: "mappin.and.ellipse") {}.popoverTip(tip)
                    case 1:
                        Button {} label: {
                            Label("選取件地點", systemImage: "mappin.and.ellipse").popoverTip(tip)
                        }
                    default: Button("選取件地點") {}.popoverTip(tip)
                    }
                }
            }
    }
}
