import AppDesignSystem
import SwiftUI

enum ItemHeaderExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "thing": ThingHeader()
        case "long": LongHeader()
        case "write": WrittenHeader().onAppear { ItemHeaderTrial.keepsBar = false }
        case "trial-nobar":
            let _ = (ItemHeaderTrial.keepsBar = true)
            WrittenHeader()
        case "trial-title": TrialPlace(way: "title")
        case "trial-envs": TrialPlace(way: "envs")
        case "trial-envsection": TrialPlace(way: "envsection")
        case "trial-inset": TrialPlace(way: "inset")
        case "trial-insetsection": TrialPlace(way: "insetsection")
        case "trial-envlist": TrialPlace(way: "envlist")
        case "trial-bottom0": TrialPlace(way: "bottom0")
        case "trial-name": TrialPlace(way: "name")
        case "trial-name-fixed": TrialPlace(way: "name-fixed")
        case "trial-name-head": TrialPlace(way: "name-head")
        case "trial-name-fixed-head": TrialPlace(way: "name-fixed-head")
        case "trial-name-long": TrialPlace(way: "name-long")
        case "trial-name-fixed-head-long": TrialPlace(way: "name-fixed-head-long")
        case "trial-rows": TrialRows()
        case "trial-footer": TrialPlace(way: "footer")
        default: MissingExample(id: id)
        }
    }
}

private struct ThingHeader: View {
    private let item = SampleData.equipment[0]
    @State private var isBorrowed = false

    var body: some View {
        List {
            ItemHeader(item.name, subtitle: "一次最多借\(item.longestLoan)天") {
                Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing, size: .header)
            } actions: {
                Button(isBorrowed ? "歸還" : "借用") { isBorrowed.toggle() }
                    .buttonStyle(.borderedProminent)
            }
            Section {
                LabeledContent("狀態", value: (isBorrowed ? LoanStatus.onLoan : item.status).rawValue)
                LabeledContent("取件地點", value: item.place.name)
                LabeledContent("開放時間", value: item.place.hours)
                LabeledContent("歸還日", value: isBorrowed ? SampleData.day(item.longestLoan, .long) : "未設定")
            }
            // Enough below it that the name scrolls away.
            Section("其他器材") {
                ForEach(SampleData.equipment.dropFirst()) { EquipmentRow(item: $0) }
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LongHeader: View {
    private let name = "屋頂菜園換土和堆肥工作坊，帶一盆自己種的香草回家"

    var body: some View {
        List {
            ItemHeader(name, subtitle: "屋頂菜園") {
                Avatar(.symbol("leaf", hue: .green), shape: .thing, size: .header)
            } actions: {
                Button("報名") {}.buttonStyle(.borderedProminent)
            }
            Section {
                Text("先把去年的土翻鬆，再拌進落葉做的堆肥。手套和鏟子都有，請穿可以弄髒的鞋子。雨天改在木工坊，做種香草的木箱。")
            }
            Section {
                LabeledContent("日期", value: SampleData.day(9, .long))
                LabeledContent("集合地點", value: "東館屋頂")
                LabeledContent("名額", value: "還有4個")
                LabeledContent("帶領的人", value: "許家禾")
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WrittenHeader: View {
    @State private var name = "屋頂菜園換土"
    @State private var day = SampleData.today
    @FocusState private var isWriting: Bool

    var body: some View {
        List {
            ItemHeader("標題", text: $name, subtitle: "每個月第一個星期六") {
                Avatar(.symbol("leaf", hue: .green), shape: .thing, size: .inline)
            }
            .focused($isWriting)
            Section {
                DatePickerRow("日期", selection: $day, displayedComponents: .date)
                LabeledContent("集合地點", value: "東館屋頂")
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isWriting {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", systemImage: "checkmark", role: .confirm) { isWriting = false }
                }
            }
        }
    }
}
