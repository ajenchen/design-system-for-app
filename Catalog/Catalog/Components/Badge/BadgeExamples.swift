import AppDesignSystem
import SwiftUI

enum BadgeExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "tabs": TabBadges()
        case "toolbar": ToolbarBadges()
        case "rows": RowBadges()
        case "dot": DotBadges()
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

private struct DotBadges: View {
    var body: some View {
        List {
            Section("今天") {
                ItemRow("投影機明天到期", subtitle: "記得還到活動中心", value: "8:00", isUnread: true) {
                    Avatar(.symbol("videoprojector", hue: .purple), shape: .thing)
                }
                ItemRow(
                    "天文望遠鏡可以取件了", subtitle: "圖書室，到\(SampleData.day(4))為止", value: "7:30", isUnread: false
                ) {
                    Avatar(.symbol("binoculars", hue: .blue), shape: .thing)
                }
            }
            Section("我的") {
                Label("通知，有新的", systemImage: "bell.badge")
                Label("借用紀錄有更新", systemImage: "clock.badge")
                Label("有新的訊息", systemImage: "message.badge")
            }
        }
    }
}
