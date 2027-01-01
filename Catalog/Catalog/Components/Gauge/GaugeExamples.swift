import AppDesignSystem
import SwiftUI

enum GaugeExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "goal": Goals()
        default: MissingExample(id: id)
        }
    }
}

private struct Goals: View {
    var body: some View {
        List {
            Section {
                gauge("春季班報名", value: 184, of: 240) { "\($0.formatted())人" }
            } footer: {
                Text("\(SampleData.day(23, .long))截止。")
            }
            Section {
                gauge("這個月的維修費", value: 18_600, of: 20_000) { SampleData.price($0) }
                    // “Consider changing the fill color to inform people about significant parts of the range.”
                    .tint(ColorToken.warning.color)
            } footer: {
                Text("離上限剩\(SampleData.price(1_400))。")
            }
        }
    }

    private func gauge(
        _ name: String, value: Double, of most: Double, written: (Double) -> String
    ) -> some View {
        let now = written(value)
        return Gauge(value: value, in: 0...most) {
            Text(name)
        } currentValueLabel: {
            Text(now)
        } minimumValueLabel: {
            Text("0")
        } maximumValueLabel: {
            Text(most.formatted(.number.notation(.compactName)))
        }
    }
}
