import AppDesignSystem
import SwiftUI

enum GroupBoxExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "single": NextWorkshop()
        default: MissingExample(id: id)
        }
    }
}

private struct NextWorkshop: View {
    /// 2027年3月13日週六, and behind it 下午1:30 or 13:30, as the phone has it.
    private var start: String {
        let later = DateComponents(day: 5, hour: 4, minute: 30)
        return (Calendar.current.date(byAdding: later, to: SampleData.today) ?? SampleData.today)
            .formatted(.dateTime.year().month().day().weekday().hour().minute())
    }

    var body: some View {
        ScrollView {
            GroupBox("做一個書架") {
                VStack(alignment: .leading) {
                    Text("\(start)，木工坊。請穿包腳的鞋子，工具由中心準備。")
                    ViewThatFits(in: .horizontal) {
                        HStack { buttons }
                        VStack(alignment: .leading) { buttons }
                    }
                    .buttonStyle(.bordered)
                    .touchTarget()
                }
                // A box puts what is narrower than it in the middle, away from its title.
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scenePadding(.vertical)
            .pageMargins()
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("加入行事曆") {}
        Button("請假") {}
    }
}
