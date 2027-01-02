import SwiftUI
import TipKit

/// Temporary: every way in which iOS could show a tip for a button with only a symbol in the title bar. Only code of
/// iOS. `testTipTrial` opens them one after the other.
struct TipTrial: View {
    let way: String
    @State private var tip = FilterTip()

    init(way: String) {
        self.way = way
        _ = TipStore.isReady
    }

    var body: some View {
        page.toolbar { ToolbarItem(placement: .topBarTrailing) { button } }
    }

    @ViewBuilder
    private var button: some View {
        switch way {
        case "trial-bar": plain.popoverTip(tip)
        case "trial-bar-words": Button("選取件地點") {}.popoverTip(tip)
        case "trial-bar-arrow": plain.popoverTip(tip, arrowEdge: .top)
        case "trial-bar-arrow-below": plain.popoverTip(tip, arrowEdge: .bottom)
        case "trial-bar-image": Button {} label: { image }.accessibilityLabel("選取件地點").popoverTip(tip)
        case "trial-bar-image-arrow":
            Button {} label: { image }.accessibilityLabel("選取件地點").popoverTip(tip, arrowEdge: .top)
        case "trial-bar-inside":
            Button {} label: { image.popoverTip(tip, arrowEdge: .top) }.accessibilityLabel("選取件地點")
        case "trial-bar-both": plain.labelStyle(.titleAndIcon).popoverTip(tip)
        default: plain
        }
    }

    private var plain: some View { Button("選取件地點", systemImage: "mappin.and.ellipse") {} }
    private var image: some View { Image(systemName: "mappin.and.ellipse") }

    @ViewBuilder
    private var page: some View {
        switch way {
        case "trial-above-inset":
            List { rows }.safeAreaInset(edge: .top) { TipView(tip, arrowEdge: .top).padding(.horizontal) }
        case "trial-above-bar":
            List { rows }.safeAreaBar(edge: .top) { TipView(tip, arrowEdge: .top).padding(.horizontal) }
        case "trial-above-row":
            List {
                Section { TipView(tip, arrowEdge: .top).listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
                Section { rows }
            }
        case "trial-hint-row":
            List {
                Section { TipView(tip).listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
                Section { rows }
            }
        default: List { rows }
        }
    }

    private var rows: some View { ForEach(SampleData.equipment.prefix(5)) { Text($0.name) } }
}
