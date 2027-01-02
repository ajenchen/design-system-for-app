import AppDesignSystem
import SwiftUI
import TipKit

/// Temporary: whether the button of a tip in the title bar keeps its name in the overflow menu, for each way to write it.
struct TipTrial: View {
    let way: String
    @State private var tip = FilterTip()

    init(way: String) {
        self.way = way
        _ = TipStore.isReady
    }

    var body: some View {
        let page = List { ForEach(SampleData.equipment.prefix(5)) { Text($0.name) } }
        if way.hasPrefix("trial-full") {
            page.toolbar {
                if #available(iOS 27, *) { ToolbarItem(placement: .topBarTrailing) { button }.visibilityPriority(.low) }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ForEach(["plus", "star", "flag", "tag", "pin", "bell", "map", "camera", "clock"], id: \.self) { symbol in
                        Button(symbol, systemImage: symbol) {}
                    }
                }
            }
        } else {
            page.toolbar { ToolbarItem(placement: .topBarTrailing) { button } }
        }
    }

    @ViewBuilder private var button: some View {
        switch way.split(separator: "-").last {
        case "image": Button {} label: { image }.accessibilityLabel("選取件地點").popoverTip(tip)
        case "outside": Button {} label: { name.labelStyle(.iconOnly) }.popoverTip(tip)
        case "inside": Button {} label: { name.labelStyle(.iconOnly).popoverTip(tip) }
        case "own": Button {} label: { name.labelStyle(OwnIconOnly()) }.popoverTip(tip)
        case "system": Button("選取件地點", systemImage: "mappin.and.ellipse") {}.labelStyle(OwnIconOnly()).popoverTip(tip)
        default: Button("選取件地點", systemImage: "mappin.and.ellipse") {}
        }
    }

    private var image: some View { Image(systemName: "mappin.and.ellipse") }
    private var name: some View { Label { Text("選取件地點") } icon: { image } }
}

/// As `.iconOnly`, but of our own.
private struct OwnIconOnly: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.icon }
}
