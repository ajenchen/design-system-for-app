import AppDesignSystem
import SwiftUI

enum DatePickerExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "form": TrialDates()
        case "optional": DatePickerOptional()
        case "range": DatePickerRange()
        case "calendar": DatePickerCalendar()
        case "several": DatePickerSeveral()
        case "longest": TrialPushed()
        case "near-end": DatePickerNearEnd()
        default: MissingExample(id: id)
        }
    }
}

private func day(_ days: Int, hour: Int = 9, minute: Int = 0) -> Date {
    let day = Calendar.current.date(byAdding: .day, value: days, to: SampleData.today) ?? SampleData.today
    return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
}

private struct DatePickerForm: View {
    @State private var pickup = day(1)
    @State private var opening = day(0, hour: 13, minute: 30)
    @State private var workshop = day(5, hour: 14)
    @State private var deadline = day(1)

    var body: some View {
        Form {
            Section {
                DatePickerRow("取件日", selection: $pickup, in: day(0)...day(30), displayedComponents: .date)
                DatePickerRow("取件時間", selection: $opening, displayedComponents: .hourAndMinute)
            } footer: {
                Text("可以預約30天以內。")
            }
            Section("工作坊") {
                DatePickerRow("開始", selection: $workshop)
                DatePickerRow("報名截止", selection: $deadline, displayedComponents: .date)
                    .disabled(true)
            }
        }
    }
}

private struct DatePickerOptional: View {
    @State private var due: Date? = day(9)
    @State private var reminder: Date?

    var body: some View {
        Form {
            Section {
                OptionalDatePicker("歸還日", selection: $due, in: day(0)...day(60))
                    .accessibilityIdentifier("due")
                OptionalDatePicker(
                    "提醒我", selection: $reminder, in: day(0)..., displayedComponents: [.date, .hourAndMinute]
                )
            } footer: {
                Text("沒有設定歸還日，就以器材的最長天數為準。")
            }
        }
    }
}

private struct DatePickerRange: View {
    @State private var start = day(2)
    @State private var end = day(5)
    @State private var opens = day(12, hour: 14)
    @State private var closes = day(12, hour: 16)

    var body: some View {
        Form {
            Section("借用期間") {
                DatePickerRow("開始", selection: $start, displayedComponents: .date)
                DatePickerRow("結束", selection: $end, in: start..., displayedComponents: .date)
                    .accessibilityIdentifier("end")
                LabeledContent("天數", value: "\(days)天")
            }
            .onChange(of: start) { old, new in end = end.following(old, to: new) }
            Section("工作坊時段") {
                DatePickerRow("開始", selection: $opens)
                DatePickerRow("結束", selection: $closes, in: opens...)
            }
            .onChange(of: opens) { old, new in closes = closes.following(old, to: new) }
        }
    }

    private var days: Int {
        (Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0) + 1
    }
}

private struct DatePickerCalendar: View {
    @State private var date = day(3)

    var body: some View {
        Form {
            Section {
                DatePicker("取件日", selection: $date, in: day(0)...day(30), displayedComponents: .date)
                    .datePickerStyle(.graphical)
            } footer: {
                Text("過去的日子和30天以後的日子不能選。")
            }
            Section {
                LabeledContent("取件地點", value: SampleData.places[0].name)
            }
        }
    }
}

private struct DatePickerSeveral: View {
    @Environment(\.calendar) private var calendar
    @State private var days = Set(
        [2, 4, 9, 11].map { Calendar.current.dateComponents([.calendar, .era, .year, .month, .day], from: day($0)) }
    )

    var body: some View {
        Form {
            Section {
                MultiDatePicker("可以值班的日子", selection: $days, in: day(0)...)
            } header: {
                Text("可以值班的日子")
            } footer: {
                Text("已選取\(days.count)天。再點一次可以取消。")
            }
        }
    }
}

/// Names that people gave to their own fields, beside the longest date there is.
private struct DatePickerLongest: View {
    @State private var signUp = day(295, hour: 22, minute: 30)
    @State private var pickup = day(295)
    @State private var back: Date? = day(295, hour: 22, minute: 30)

    var body: some View {
        Form {
            DatePickerRow("二樓陶藝教室週末進階拉坏工作坊的報名截止時間", selection: $signUp)
            DatePickerRow("攝影棚的燈光組和三腳架預計取件日", selection: $pickup, displayedComponents: .date)
            OptionalDatePicker(
                "整組露營器材最晚要歸還到東館櫃台的時間", selection: $back, displayedComponents: [.date, .hourAndMinute]
            )
        }
        // A name that somebody gave can have several lines beside a switch.
        .rows(.fromTop)
    }
}

/// The date is the last row and stands near the lower edge of an iPhone, where a calendar has no room below it.
private struct DatePickerNearEnd: View {
    @State private var pickup = day(1)

    var body: some View {
        Form {
            Section {
                LabeledContent("器材", value: "投影機")
                LabeledContent("地點", value: SampleData.places[0].name)
                LabeledContent("借用人", value: "林以澄")
                LabeledContent("團體", value: "星空觀察社")
                LabeledContent("用途", value: "社區電影之夜")
            }
            Section {
                LabeledContent("數量", value: "1台")
                LabeledContent("配件", value: "電源線、遙控器")
                LabeledContent("取件方式", value: "自己來拿")
                DatePickerRow("取件日", selection: $pickup, in: day(0)...day(30), displayedComponents: .date)
                    .accessibilityIdentifier("pickup")
            }
        }
    }
}

/// A trial: the date of iOS and ours on a page that is there from the start, and once more after the page was laid out.
private struct TrialDates: View {
    @State private var date = day(1)
    @State private var isAgain = false

    var body: some View {
        Form {
            Section("只有 iOS") {
                DatePicker("日期", selection: $date, displayedComponents: .date)
                DatePicker("日期和時間", selection: $date)
            }
            Section("我們的") { DatePickerRow("日期", selection: $date, displayedComponents: .date) }
            Section("只有 iOS，晚一點才出現") {
                if isAgain { DatePicker("日期", selection: $date, displayedComponents: .date) }
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            isAgain = true
        }
    }
}

/// The same on a page that somebody opens.
private struct TrialPushed: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack(path: $path) {
            Text("第一頁").navigationDestination(for: Int.self) { _ in TrialDates() }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            path = [1]
        }
    }
}
