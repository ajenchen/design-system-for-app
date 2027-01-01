import AppDesignSystem
import SwiftUI

enum LoadMoreRowExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "loading": LoadMoreOnce(isOffline: false)
        case "failed": LoadMoreOnce(isOffline: true)
        case "paging": LoadMorePaging()
        case "slow": LoadMorePaging(wait: .seconds(8))
        default: MissingExample(id: id)
        }
    }
}

private struct LoadMoreOnce: View {
    let isOffline: Bool

    var body: some View {
        List {
            Section("器材") {
                ForEach(SampleData.equipment.prefix(6)) { EquipmentRow(item: $0) }
                LoadMoreRow(hasMore: true) {
                    if isOffline { throw URLError(.notConnectedToInternet) }
                    try await Task.sleep(for: .seconds(3600))
                }
            }
        }
    }
}

private struct LoadMorePaging: View {
    private static let names = ["把手", "書架層板", "延長線", "投影布幕", "掛鉤", "百葉窗", "水龍頭", "門擋"]
    private static let page = 20

    var wait = Duration.milliseconds(200)

    @State private var shown = page

    var body: some View {
        List {
            Section("維修紀錄") {
                ForEach(0..<shown, id: \.self) { number in
                    ItemRow(Self.names[number % Self.names.count], subtitle: "第\(number + 1)筆，已修好")
                }
                LoadMoreRow(hasMore: shown < Self.page * 4) {
                    try await Task.sleep(for: wait)
                    shown += Self.page
                }
            }
        }
        .accessibilityIdentifier("shown-\(shown)")
    }
}
