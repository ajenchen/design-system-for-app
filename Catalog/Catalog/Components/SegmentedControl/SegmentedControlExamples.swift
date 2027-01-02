import AppDesignSystem
import SwiftUI

enum SegmentedControlExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "views": SwitchingViews()
        case "views-large": SwitchingViews(title: .large)
        case "scrolled": ScrolledSegments()
        case "in-bar": SegmentsAsTitle()
        case "form": SegmentsInForm()
        // iOS's own search field in the same place, scrolled by the same amount.
        case "search-ios": ScrolledSearch()
        default: MissingExample(id: id)
        }
    }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// A date with its year, as the date picker of iOS and the page of an event in Calendar write it: `calendar-event`.
    fileprivate static var fullDay: Self { .dateTime.year().month().day() }
}

private struct SwitchingViews: View {
    private enum Page: String, CaseIterable, Identifiable {
        case info = "資料"
        case bookings = "預約"
        case history = "紀錄"

        var id: String { rawValue }
    }

    var title = NavigationBarItem.TitleDisplayMode.inline
    @State private var page = Page.info

    var body: some View {
        NavigationStack {
            List {
                switch page {
                case .info:
                    Section {
                        LabeledContent("取件地點", value: "攝影棚")
                        LabeledContent("開放時間", value: SampleData.hours(13, 21))
                        LabeledContent("最長天數", value: "7天")
                    }
                    Section("附件") {
                        Text("快拆板")
                        Text("收納袋")
                        Text("腳架綁帶")
                    }
                    Section("最近借過的人") { LoanRows(count: 14) }
                case .bookings:
                    ForEach(SampleData.people) { person in
                        ItemRow(person.name, subtitle: person.team) { Avatar(.image(person.face, name: person.name)) }
                    }
                case .history:
                    LoanRows()
                }
            }
            // Another page begins at its top, and not as far down as the one before.
            .id(page)
            .segmentedBar {
                Picker("內容", selection: $page) {
                    ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .navigationTitle("三腳架")
            // The page of one thing has a small title: `settings-about`. One example has the row below a large one.
            .navigationBarTitleDisplayMode(title)
        }
    }
}

/// A page that opens over another one and says with its two choices what it is.
private struct SegmentsAsTitle: View {
    private enum Kind: String, CaseIterable, Identifiable {
        case loan = "借用"
        case booking = "預約"

        var id: String { rawValue }
    }

    @State private var kind = Kind.loan
    @State private var day = SampleData.today

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { Text($0.name) }
                .navigationTitle("器材")
        }
        .sheet(isPresented: .constant(true)) {
            NavigationStack {
                Form {
                    LabeledContent("器材", value: "三腳架")
                    if kind == .booking { DatePickerRow("取件日", selection: $day, displayedComponents: .date) }
                    let start = kind == .booking ? day : SampleData.today
                    LabeledContent("歸還日", value: start.addingTimeInterval(7 * 86_400), format: .fullDay)
                }
                // Not seen, but VoiceOver and the way back need it.
                .navigationTitle("借用或預約")
                // A sheet has a small title (`reminders-new-list`), and a large one would stand below the choices.
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) {} }
                    ToolbarItem(placement: .principal) {
                        Picker("要做什麼", selection: $kind) {
                            ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(kind == .loan ? "確認借用" : "確認預約", systemImage: "checkmark", role: .confirm) {}
                    }
                }
            }
        }
    }
}

private struct SegmentsInForm: View {
    private enum Pickup: String, CaseIterable, Identifiable {
        case counter = "自己來拿"
        case delivery = "送到教室"

        var id: String { rawValue }
    }

    @State private var pickup = Pickup.delivery
    @State private var room = "二樓陶藝教室"

    var body: some View {
        Form {
            Section("怎麼取件") {
                Picker("怎麼取件", selection: $pickup) {
                    ForEach(Pickup.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                switch pickup {
                case .counter: LabeledContent("取件地點", value: "東館櫃台")
                case .delivery: TextField("教室", text: $room).accessibilityLabel("教室")
                }
            }
            Section {
                LabeledContent("取件日", value: SampleData.today.addingTimeInterval(4 * 86_400), format: .fullDay)
                LabeledContent("歸還日", value: SampleData.today.addingTimeInterval(7 * 86_400), format: .fullDay)
            }
        }
    }
}
