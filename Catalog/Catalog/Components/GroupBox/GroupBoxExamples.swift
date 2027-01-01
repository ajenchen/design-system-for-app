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
    var body: some View {
        ScrollView {
            GroupBox("做一個書架") {
                VStack(alignment: .leading) {
                    Text("3月13日週六\(SampleData.time(13, 30))，木工坊。請穿包腳的鞋子，工具由中心準備。")
                    ViewThatFits(in: .horizontal) {
                        HStack { buttons }
                        VStack(alignment: .leading) { buttons }
                    }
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
        Button("加入行事曆", systemImage: "calendar.badge.plus") {}
        Button("請假") {}
    }
}
