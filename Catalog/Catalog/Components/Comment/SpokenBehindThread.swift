import AppDesignSystem
import SwiftUI
import UIKit

/// What VoiceOver reaches while a thread stands in front of the page, and what the ways of leaving something out do in
/// a list. A test cannot say it: on iOS 27 its tree also has what `accessibilityHidden` takes away from VoiceOver.
struct SpokenBehindThread: View {
    @State private var spoken = ""

    var body: some View {
        VStack {
            List {
                Text("每一列都在")
                Text("藏起來的字").accessibilityHidden(true)
                pair("容器").accessibilityElement(children: .contain).accessibilityHidden(true)
                pair("忽略").accessibilityElement(children: .ignore).accessibilityHidden(true)
            }
            List { Text("藏起來的清單") }.accessibilityHidden(true)
            List {
                Text("頁面上別的字")
                Comment("後面的留言", by: SampleData.people[0].item, at: SampleData.today)
            }
            .replyThread(item: .constant(Optional("1"))) { _ in
                Comment("前面的留言", by: SampleData.people[1].item, at: SampleData.today)
            }
            HStack {
                Button("舊的列印中", systemImage: "printer", isWorking: true) {}.labelStyle(.iconOnly)
                Button("沒在做的列印", systemImage: "printer", isWorking: false) {}.labelStyle(.iconOnly)
                Button {} label: {
                    WorkingButtonLabel(title: "新的列印中", systemImage: "printer", isWorking: true)
                        .accessibilityLabel("新的列印中")
                }
                .labelStyle(.iconOnly)
                Button {} label: {
                    WorkingButtonLabel(title: "新的有字", systemImage: "printer", isWorking: true)
                        .accessibilityLabel("新的有字")
                }
                Button("舊的有字", systemImage: "printer", isWorking: true) {}
            }
            .buttonStyle(.bordered)
            if !spoken.isEmpty { Text(spoken).font(.footnote).accessibilityIdentifier("spoken") }
        }
        .task {
            try? await Task.sleep(for: .seconds(4))
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            spoken = windows.flatMap { reached(in: $0) }.joined(separator: "、")
            print("SPOKEN \(spoken)")
        }
    }

    private func pair(_ name: String) -> some View {
        HStack {
            Text("\(name)的前半")
            Text("\(name)的後半")
        }
    }

    /// As VoiceOver goes through the page: what has elements of its own says which, any other view has its subviews.
    private func reached(in object: NSObject, depth: Int = 0) -> [String] {
        guard depth < 80, !object.accessibilityElementsHidden else { return [] }
        if object.isAccessibilityElement { return [object.accessibilityLabel ?? "?"] }
        if let list = object as? UICollectionView {
            return list.visibleCells.flatMap { reached(in: $0, depth: depth + 1) }
        }
        if let elements = object.accessibilityElements {
            return elements.compactMap { $0 as? NSObject }.flatMap { reached(in: $0, depth: depth + 1) }
        }
        return (object as? UIView)?.subviews.flatMap { reached(in: $0, depth: depth + 1) } ?? []
    }
}
