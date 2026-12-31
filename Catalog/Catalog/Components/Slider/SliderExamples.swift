import AppDesignSystem
import SwiftUI

enum SliderExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "ends": SliderEnds()
        case "steps": SliderSteps()
        case "neutral": SliderNeutral()
        default: MissingExample(id: id)
        }
    }
}

private struct SliderEnds: View {
    @State private var light = 0.6
    @State private var heat = 0.3

    var body: some View {
        Form {
            Section("補光燈亮度") {
                Slider(value: $light) {
                    Text("補光燈亮度")
                } minimumValueLabel: {
                    Image(systemName: "sun.min").accessibilityHidden(true)
                } maximumValueLabel: {
                    Image(systemName: "sun.max").accessibilityHidden(true)
                }
            }
            Section {
                Slider(value: $heat) {
                    Text("暖氣強度")
                } minimumValueLabel: {
                    Image(systemName: "thermometer.low").accessibilityHidden(true)
                } maximumValueLabel: {
                    Image(systemName: "thermometer.high").accessibilityHidden(true)
                }
                .disabled(true)
            } header: {
                Text("暖氣強度")
            } footer: {
                Text("攝影棚開放時才能調整暖氣。")
            }
        }
    }
}

private struct SliderSteps: View {
    private static let sizes = ["特小", "小", "標準", "大", "特大"]

    @State private var size = 2.0

    var body: some View {
        Form {
            Section("名牌上的字") {
                Slider(value: $size, in: 0...4, step: 1) {
                    Text("名牌上的字")
                } minimumValueLabel: {
                    Image(systemName: "textformat.size.smaller").accessibilityHidden(true)
                } maximumValueLabel: {
                    Image(systemName: "textformat.size.larger").accessibilityHidden(true)
                }
                .accessibilityValue(Self.sizes[Int(size)])
            }
        }
    }
}

private struct SliderNeutral: View {
    @State private var warmth = 0.25

    var body: some View {
        Form {
            Section("色溫") {
                Slider(value: $warmth, in: -1...1, neutralValue: 0) {
                    Text("色溫")
                } minimumValueLabel: {
                    Image(systemName: "snowflake").accessibilityHidden(true)
                } maximumValueLabel: {
                    Image(systemName: "flame").accessibilityHidden(true)
                }
                .accessibilityValue(warmth > 0 ? "偏暖" : warmth < 0 ? "偏冷" : "標準")
            }
        }
    }
}
