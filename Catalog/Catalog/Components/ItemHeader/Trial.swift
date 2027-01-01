import AppDesignSystem
import SwiftUI

/// Temporary. A page whose fields count their lines in one way. The button tells what happened since the last tap.
struct FoldTrialPage<Page: View>: View {
    private let page: Page

    init(way: String, @ViewBuilder page: () -> Page) {
        FoldTrial.way = String(way.dropFirst("trial-".count))
        self.page = page()
    }

    var body: some View { page.overlay(alignment: .topLeading) { TrialButton() } }
}

private struct TrialButton: View {
    @State private var says = "nothing"

    var body: some View {
        Button("紀錄") {
            says = FoldTrial.lines.joined(separator: " ¦ ")
            FoldTrial.lines = []
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("trial")
        .accessibilityValue(says)
    }
}

/// Everything that moves a list: the finger, the list by itself, and the bar.
struct ScrollTrial: ViewModifier {
    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { old, new, context in
                let speed = context.velocity?.dy ?? 0
                FoldTrial.say("\(old) → \(new), \(speed) a second")
            }
            .onScrollGeometryChange(for: [Int].self) { place in
                [place.contentOffset.y, place.contentInsets.top, place.contentInsets.bottom, place.contentSize.height]
                    .map { Int(($0 * 10).rounded()) }
            } action: { _, new in
                FoldTrial.say("at \(new[0]) top \(new[1]) bottom \(new[2]) high \(new[3])")
            }
            .overlay(alignment: .trailing) { TrialButton() }
    }
}

/// The page of `write` without `ItemHeader`: the name in a row without a card.
struct NameOfPage: View {
    /// Whether the place in the bar is empty while the name is in sight. Without this and `isRemoved` the title is always
    /// there, and nothing on the page is ours.
    private let isEmpty: Bool
    /// Whether the title is taken out of the bar while the name is in sight.
    private let isRemoved: Bool
    @State private var isNameVisible = true

    init(isEmpty: Bool = false, isRemoved: Bool = false) {
        self.isEmpty = isEmpty
        self.isRemoved = isRemoved
    }

    var body: some View {
        List {
            Section {
                Text("屋頂菜園換土").font(.title2.weight(.semibold)).padding(.vertical, 10)
                    .onScrollVisibilityChange(threshold: 0.1) { isNameVisible = $0 }
                    .listRowBackground(Color.clear)
            }
            Section {
                LabeledContent("日期", value: "4月3日")
                LabeledContent("集合地點", value: "東館屋頂")
            }
            Section("要借的器材") {
                ForEach(SampleData.equipment) { EquipmentRow(item: $0) }
            }
        }
        .navigationTitle("屋頂菜園換土")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: isRemoved && isNameVisible ? .title : nil)
        .toolbar {
            if isEmpty, isNameVisible { ToolbarItem(placement: .principal) { Color.clear } }
        }
    }
}
