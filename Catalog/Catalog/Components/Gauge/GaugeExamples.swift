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
                gauge("春季班報名", value: 184, of: 240, unit: "人")
            } footer: {
                Text("\(SampleData.day(23, .long))截止。")
            }
            Section {
                gauge("這個月的維修費", value: 18_600, of: 20_000, unit: "元")
                    // “Consider changing the fill color to inform people about significant parts of the range.”
                    .tint(ColorToken.warning.color)
            } footer: {
                Text("離上限剩1,400元。")
            }
        }
    }

    private func gauge(_ name: String, value: Double, of most: Double, unit: String) -> some View {
        Gauge(value: value, in: 0...most) {
            Text(name)
        } currentValueLabel: {
            Text("\(value.formatted())\(unit)")
        } minimumValueLabel: {
            Text("0")
        } maximumValueLabel: {
            Text(most.formatted(.number.notation(.compactName)))
        }
    }
}
