import AppDesignSystem
import SwiftUI

enum BadgeExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "tabs": TabBadges()
        case "toolbar": ToolbarBadges()
        case "rows": RowBadges()
        default: MissingExample(id: id)
        }
    }
}

private struct TabBadges: View {
    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                NavigationStack {
                    List(SampleData.equipment) { item in
                        ItemRow(item.name, subtitle: item.place.name) {
                            Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                        }
                    }
                    .navigationTitle("器材")
                }
            }
            Tab("借用", systemImage: "calendar") { Color.clear }
                .badge(3)
            Tab("訊息", systemImage: "message") { Color.clear }
                .badge(128)
            Tab("我的", systemImage: "person") { Color.clear }
                .badge(0)
        }
    }
}

private struct ToolbarBadges: View {
    var body: some View {
        List(SampleData.equipment.prefix(4)) { item in
            ItemRow(item.name, subtitle: item.place.name) {
                Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("借用籃", systemImage: "basket") {}
                    .badge(2)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button("通知，有新的", systemImage: "bell.badge") {}
            }
        }
    }
}

private struct RowBadges: View {
    var body: some View {
        List {
            Section("取件地點") {
                Label("攝影棚", systemImage: "camera").badge(12)
                Label("圖書室", systemImage: "books.vertical").badge(1_204)
                Label("屋頂菜園", systemImage: "leaf").badge(0)
            }
            Section("等我處理") {
                Label("逾期沒還", systemImage: "exclamationmark.circle")
                    .badge(2)
                    .badgeProminence(.increased)
                Label("等我同意", systemImage: "checkmark.circle")
                    .badge(5)
                    .badgeProminence(.increased)
            }
            Section("工作坊") {
                Label("春季工作坊", systemImage: "hammer").badge("新")
            }
        }
    }
}

