import AppDesignSystem
import SwiftUI
import TipKit

enum TipExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "inline": InlineTip()
        case "without": InlineTip(hasTip: false)
        case "popover": PopoverTip()
        case "title-bar": TitleBarTip()
        default: if id.hasPrefix("trial-") { TipTrial(way: id) } else { MissingExample(id: id) }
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
    private let hasTip: Bool
    @State private var tip = ReminderTip()

    init(hasTip: Bool = true) {
        self.hasTip = hasTip
        _ = TipStore.isReady
    }

    var body: some View {
        List {
            if hasTip {
                Section {
                    // The list draws the card. In light the tip itself has the grey of the page: “use the grouped
                    // background colors … when you have a grouped table view”,
                    // https://developer.apple.com/design/human-interface-guidelines/color
                    TipView(tip) { _ in tip.invalidate(reason: .actionPerformed) }
                        .tipBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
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
                    // On the symbol: on a `Button(_:systemImage:)` iOS 27.3 shows no tip here. With its name as well: “Check
                    // that each toolbar and tab bar item that isn’t text-only has both an icon and a title”,
                    // https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo
                    Button { tip.invalidate(reason: .actionPerformed) } label: {
                        Label { Text("選取件地點") } icon: { Image(systemName: "mappin.and.ellipse").popoverTip(tip) }
                    }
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
