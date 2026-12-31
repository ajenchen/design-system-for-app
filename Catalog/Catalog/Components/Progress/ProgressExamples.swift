import AppDesignSystem
import SwiftUI

enum ProgressExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "waiting": WaitingScreen()
        case "skeleton": SkeletonList()
        case "amount": KnownAmount()
        case "button": ButtonAtWork()
        case "long-job": LongJob()
        case "round-ios": NativeRounds()
        default: MissingExample(id: id)
        }
    }
}

private struct WaitingScreen: View {
    var body: some View {
        List {}
            .contentState(.loading("正在產生借用報表"))
    }
}

private struct SkeletonList: View {
    var body: some View {
        // The rows that are on their way, with any texts: these are never seen.
        List(SampleData.equipment) { EquipmentRow(item: $0) }
            .redacted(reason: .placeholder)
            .accessibilityRepresentation { ProgressView("正在載入器材") }
    }
}

private struct KnownAmount: View {
    var body: some View {
        List {
            Section("匯入器材") {
                ProgressView(value: 32, total: 50) {
                    Text("正在匯入器材清單")
                } currentValueLabel: {
                    Text("50件裡的第32件")
                }
            }
        }
    }
}

private struct ButtonAtWork: View {
    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("器材", value: "天文望遠鏡")
                LabeledContent("取件日", value: SampleData.day(4, .long))
            }
            .navigationTitle("預約")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { ProgressView().accessibilityLabel("送出中⋯") }
                    .staysWithSymbols()
            }
        }
    }
}

private struct LongJob: View {
    var body: some View {
        List {
            Section {
                ProgressView(value: 0.4) {
                    Text("正在上傳教學照片")
                } currentValueLabel: {
                    Text("還有12張，大約2分鐘")
                }
                // Not in the label of the progress: iOS reads that as one thing, and a button in it is gone.
                Button("取消上傳") {}
            } footer: {
                Text("可以離開這個畫面，上傳完會通知你。")
            }
            Section("已上傳") {
                ForEach(SampleData.equipment.prefix(3)) { item in
                    ItemRow(item.name + "使用教學", subtitle: item.place.name) {
                        Avatar(.symbol("photo", hue: item.hue), shape: .thing)
                    }
                }
            }
        }
    }
}

/// Nothing but iOS: which of these draws a ring as far as the value, and which only turns.
private enum NativeRound: String, CaseIterable {
    case plain = "ProgressView"
    case circular = ".circular"
    case large = ".circular .large"
    case gauge = "Gauge"

    @MainActor @ViewBuilder
    var view: some View {
        switch self {
        case .plain: ProgressView(value: 0.45)
        case .circular: ProgressView(value: 0.45).progressViewStyle(.circular)
        case .large: ProgressView(value: 0.45).progressViewStyle(.circular).controlSize(.large)
        case .gauge: Gauge(value: 0.45) {}.gaugeStyle(.accessoryCircularCapacity)
        }
    }
}

private struct NativeRounds: View {
    var body: some View {
        List {
            Section("清單") {
                ForEach(NativeRound.allCases, id: \.self) { round in
                    LabeledContent(round.rawValue) { round.view }
                }
            }
            Section("照片上") {
                ForEach(NativeRound.allCases, id: \.self) { round in
                    LabeledContent(round.rawValue) {
                        round.view
                            .frame(width: 80, height: 80)
                            .background(.regularMaterial)
                            .background { Painting.workshop.image().resizable() }
                    }
                }
            }
        }
    }
}
