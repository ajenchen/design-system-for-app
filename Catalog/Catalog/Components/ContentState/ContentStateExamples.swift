import AppDesignSystem
import SpecRecorder
import SwiftUI

enum ContentStateExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "first-use": FirstUse()
        case "filtered": NothingLeft()
        case "failed": NotLoaded(.failed("無法載入器材", description: "伺服器沒有回應，過幾分鐘再試一次。"))
        case "offline": NotLoaded(.offline)
        case "not-found": NotThere()
        case "no-permission": NotAllowed()
        case "no-permission-ios": NativeNotAllowed()
        case "section": SectionStates()
        case "section-ios": NativeSectionStates()
        case "kept": KeptContent()
        default: MissingExample(id: id)
        }
    }
}

private struct FirstUse: View {
    var body: some View {
        List {}
            .contentState(
                .empty("沒有喜好項目", systemImage: "star", description: "加入常借的器材，下次從這裡直接借。")
            ) {
                Button("找器材") {}
            }
    }
}

private struct NothingLeft: View {
    @State private var isFiltered = true

    var body: some View {
        List(isFiltered ? [] : SampleData.equipment) { EquipmentRow(item: $0) }
            .contentState(isFiltered ? .empty(
                "沒有符合的器材", systemImage: "line.3.horizontal.decrease", description: "木工坊現在沒有可借用的器材。"
            ) : .ready) {
                Button("移除過濾條件") { isFiltered = false }
            }
    }
}

private struct NotLoaded: View {
    @State private var state: ContentState

    init(_ state: ContentState) {
        _state = State(initialValue: state)
    }

    var body: some View {
        List(state == .ready ? SampleData.equipment : []) { EquipmentRow(item: $0) }
            .contentState(state, retry: load)
            .refreshable { await load() }
    }

    private func load() async {
        state = .loading("正在載入器材")
        try? await Task.sleep(for: .seconds(2))
        state = .ready
    }
}

/// A link that somebody sent, to something that is gone.
private struct NotThere: View {
    var body: some View {
        List {}
            .contentState(.notFound("找不到這件器材", description: "連結可能無效，或這件器材已不再外借。")) {
                Button("回到器材清單") {}
            }
    }
}

private struct NotAllowed: View {
    @State private var hasAsked = false

    var body: some View {
        List {}
            .contentState(.noPermission(
                "只有櫃台人員看得到",
                description: hasAsked ? "要求已傳送給東館櫃台。" : "要聯絡借用人，請東館櫃台讓你看聯絡方式。"
            )) {
                if !hasAsked { Button("請求取用權") { hasAsked = true } }
            }
    }
}

/// Only iOS, to compare: the same symbol and texts as in `NotAllowed`.
private struct NativeNotAllowed: View {
    var body: some View {
        List {}
            .overlay {
                ContentUnavailableView {
                    Label("只有櫃台人員看得到", systemImage: "lock")
                } description: {
                    Text("要聯絡借用人，請東館櫃台讓你看聯絡方式。")
                } actions: {
                    Button("請求取用權") {}
                }
            }
    }
}

/// First what `NativeSectionStates` has, so that both are seen and measured at the largest size too.
private struct SectionStates: View {
    var body: some View {
        List {
            Section("維修進度") {
                ContentStateRow(.failed("無法載入維修進度"), retry: { try? await Task.sleep(for: .seconds(3)) })
            }
            Section("借用人的聯絡方式") {
                ContentStateRow(.noPermission("只有櫃台人員看得到", description: "需要聯絡借用人時，請洽東館櫃台。"))
            }
            Section("借用紀錄") {
                ContentStateRow(.empty("沒有借用紀錄"))
            }
            Section("今天的工作坊") {
                ContentStateRow(.loading("正在載入工作坊"))
            }
        }
    }
}

/// Only iOS, to compare: the same symbol, texts and button as in `SectionStates`. The parts of the row with the lock
/// are elements of their own, so that the recording has their frames.
private struct NativeSectionStates: View {
    var body: some View {
        List {
            Section("維修進度") {
                Text("無法載入維修進度")
                Button("再試一次") {}
            }
            Section("借用人的聯絡方式") {
                Label {
                    Text("只有櫃台人員看得到")
                    Text("需要聯絡借用人時，請洽東館櫃台。")
                } icon: {
                    Image(systemName: "lock")
                }
                .accessibilityElement(children: .contain)
            }
        }
    }
}

/// Without a connection people still see what was saved, and how old it is, until there is one again.
private struct KeptContent: View {
    @State private var equipment = SampleData.equipment
    @State private var isOffline = true

    var body: some View {
        NavigationStack {
            List(equipment) { item in NavigationLink(value: item) { EquipmentRow(item: item) } }
                .navigationDestination(for: Equipment.self) { EquipmentDetail(item: $0, in: $equipment) }
                .navigationTitle("器材")
                .navigationSubtitle(isOffline ? "離線 · \(SampleData.ago(hours: 1))更新" : "")
                .refreshable { await load() }
                .onNetworkReturn(isOffline: isOffline) { await load() }
        }
    }

    private func load() async {
        try? await Task.sleep(for: .seconds(1))
        isOffline = false
    }
}
