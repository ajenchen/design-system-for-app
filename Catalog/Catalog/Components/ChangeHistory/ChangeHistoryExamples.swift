import AppDesignSystem
import SwiftUI

enum ChangeHistoryExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "days": ChangesByDay()
        case "fields": SeveralFields()
        case "members": MembersChanged()
        case "longest": LongestTexts()
        default: MissingExample(id: id)
        }
    }
}

private struct Change: Identifiable {
    let id = UUID()
    let author: PersonItem
    var date: Date
    var summary: String?
    var fields: [FieldChange] = []
}

private extension PersonItem {
    static let he = person("he")
    static let cheng = person("cheng")
    static let mu = person("mu")
    static let longest = Volunteers.longest[0]

    private static func person(_ id: String) -> PersonItem {
        SampleData.people.first { $0.id == id }!.item
    }
}

/// Days before the day of the examples, at a time of day.
private func date(_ days: Int, _ hour: Int, _ minute: Int) -> Date {
    let calendar = Calendar.current
    let day = calendar.date(byAdding: .day, value: -days, to: SampleData.today)!
    return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
}

private struct History: View {
    let changes: [Change]

    var body: some View {
        List {
            ChangeHistory(changes, date: \.date) { change in
                if let summary = change.summary {
                    ChangeRow(summary, by: change.author, at: change.date)
                } else {
                    ChangeRow(change.fields, by: change.author, at: change.date)
                }
            }
        }
    }
}

private struct ChangesByDay: View {
    var body: some View {
        History(changes: [
            Change(author: .cheng, date: date(0, 8, 42), fields: [
                FieldChange("狀態", from: "可借用", to: "借出中"),
            ]),
            Change(author: .he, date: date(1, 16, 5), fields: [
                FieldChange("取件地點", from: "東館櫃台", to: "攝影棚"),
            ]),
            Change(author: .he, date: date(1, 15, 58), fields: [
                FieldChange("最長天數", from: "5天", to: "7天"),
            ]),
            Change(author: .mu, date: date(6, 10, 20), summary: "新增了這件器材"),
        ])
    }
}

private struct SeveralFields: View {
    var body: some View {
        History(changes: [
            Change(author: .he, date: date(0, 8, 30), fields: [
                FieldChange("狀態", from: "維修中", to: "可借用"),
                FieldChange("取件地點", from: "木工坊", to: "東館櫃台"),
                FieldChange("最長天數", from: "3天", to: "5天"),
            ]),
            Change(author: .cheng, date: date(1, 17, 12), fields: [
                FieldChange("狀態", from: "可借用", to: "維修中"),
            ]),
            Change(author: .cheng, date: date(1, 17, 10), summary: "編輯了使用說明"),
        ])
    }
}

private struct MembersChanged: View {
    var body: some View {
        History(changes: [
            Change(author: .he, date: date(0, 8, 51), fields: [
                FieldChange("幫忙的人", added: ["林以澄", "葉沐恩"], removed: ["許家禾"]),
            ]),
            Change(author: .he, date: date(0, 8, 47), fields: [
                FieldChange("主題", added: ["木工", "照明"]),
                FieldChange("歸還日", from: nil, to: SampleData.day(4, .long)),
                FieldChange("備註", from: "缺一顆電池", to: nil),
            ]),
            Change(author: .mu, date: date(1, 11, 3), fields: [
                FieldChange("主題", removed: ["露營"]),
            ]),
        ])
    }
}

private struct LongestTexts: View {
    var body: some View {
        History(changes: [
            Change(author: .longest, date: date(1, 10, 58), fields: [
                FieldChange(
                    "報名的人需要自己準備的工具和材料",
                    from: "護目鏡、工作手套、捲尺和鉛筆，其他的現場都有，用完放回原來的抽屜",
                    to: "護目鏡、工作手套、捲尺、鉛筆和一條圍裙，砂紙請先在西館櫃台領，一個人三張"
                ),
                FieldChange("可以代替老師開門的人", added: [Volunteers.longest[0].name, "林以澄", "葉沐恩", "許家禾"]),
            ]),
            Change(author: .he, date: date(1, 10, 12), fields: [
                FieldChange("狀態", from: "可借用", to: "借出中"),
            ]),
        ])
    }
}
