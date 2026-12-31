import SwiftUI
import TipKit

/// A tip on a button that has only a symbol, in the title bar. On a button in the list the same tip comes: Tip/popover.
struct TipOnTitleBarButton: View {
    private struct PlaceTip: Tip {
        // A new tip every time, so that the page always shows it.
        let id = UUID().uuidString

        var title: Text { Text("只看附近的器材") }
        var message: Text? { Text("選好取件地點，下次打開還會記得。") }
    }

    private static let isReady = (try? Tips.configure([.displayFrequency(.immediate)])) != nil

    @Environment(\.isOurs) private var isOurs
    @State private var tip = PlaceTip()

    init() { _ = Self.isReady }

    var body: some View {
        List {
            if isOurs { Section { TipView(tip) } }
            ForEach(SampleData.equipment.prefix(5)) { Text($0.name) }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isOurs { button } else { button.popoverTip(tip) }
            }
        }
    }

    private var button: some View { Button("選取件地點", systemImage: "mappin.and.ellipse") {} }
}
