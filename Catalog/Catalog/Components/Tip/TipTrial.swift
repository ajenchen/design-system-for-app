import AppDesignSystem
import SwiftUI
import TipKit

/// Temporary: on what a tip in the title bar can hang when the button has a symbol and a name, what the overflow menu
/// says of each, and what is left of a tip in a list once it is closed. `testTipTrial` opens them one after the other.
struct TipTrial: View {
    let way: String
    @State private var tip = FilterTip()
    @State private var tips = TipGroup { FilterTip() }
    @State private var isShown = true

    init(way: String) {
        self.way = way
        _ = TipStore.isReady
    }

    var body: some View {
        if way.hasPrefix("trial-full") {
            page.toolbar {
                if #available(iOS 27, *) { ToolbarItem(placement: .topBarTrailing) { button }.visibilityPriority(.low) }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ForEach(["plus", "star", "flag", "tag", "pin", "bell", "map", "camera", "clock"], id: \.self) { symbol in
                        Button(symbol, systemImage: symbol) {}
                    }
                }
            }
        } else if way.hasPrefix("trial-bar") {
            page.toolbar { ToolbarItem(placement: .topBarTrailing) { button } }
        } else {
            page
        }
    }

    @ViewBuilder private var button: some View {
        switch way.split(separator: "-").last {
        case "image": Button {} label: { image }.accessibilityLabel("選取件地點").popoverTip(tip)
        case "icon": Button {} label: { Label { Text("選取件地點") } icon: { image.popoverTip(tip) } }
        case "label": Button {} label: { Label("選取件地點", systemImage: "mappin.and.ellipse").popoverTip(tip) }
        case "outside": Button {} label: { Label { Text("選取件地點") } icon: { image } }.popoverTip(tip)
        case "hosted": Button {} label: { Label { Text("選取件地點") } icon: { image }.labelStyle(.iconOnly).popoverTip(tip) }
        default: Button("選取件地點", systemImage: "mappin.and.ellipse") {}
        }
    }

    private var image: some View { Image(systemName: "mappin.and.ellipse") }

    private var page: some View {
        List {
            switch way {
            case "trial-closed-section": Section { inList(TipView(tip)) }
            case "trial-closed-group": if let tip = tips.currentTip { Section { inList(TipView(tip)) } }
            case "trial-closed-updates": if isShown { Section { inList(TipView(tip)) } }
            case "trial-arrow": Section { inList(TipView(tip, arrowEdge: .bottom)) }
            default: EmptyView()
            }
            Section("借用中") { ForEach(SampleData.equipment.prefix(5)) { Text($0.name) } }
        }
        .task { for await shown in tip.shouldDisplayUpdates { isShown = shown } }
    }

    private func inList(_ tip: some View) -> some View {
        tip.tipBackground(Color.clear).listRowInsets(EdgeInsets())
    }
}
