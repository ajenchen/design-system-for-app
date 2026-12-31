import AppDesignSystem
import SwiftUI

enum StepperExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "value": StepperValue()
        case "limits": StepperLimits()
        case "typing": StepperTyping()
        default: MissingExample(id: id)
        }
    }
}

private struct StepperValue: View {
    @State private var days = 3
    @State private var people = 12
    @State private var minutes = 90

    var body: some View {
        Form {
            Section("借用") {
                Stepper("借\(days)天", value: $days, in: 1...14)
            }
            Section("工作坊") {
                Stepper("\(people)人參加", value: $people, in: 1...30)
                Stepper("每場\(minutes)分鐘", value: $minutes, in: 30...180, step: 15)
            }
        }
    }
}

private struct StepperLimits: View {
    @State private var chairs = 1
    @State private var lamps = 4
    @State private var keys = 1

    var body: some View {
        Form {
            Section {
                Stepper("\(chairs)張折疊椅", value: $chairs, in: 1...20)
            } footer: {
                Text("至少借1張。")
            }
            Section {
                Stepper("\(lamps)盞露營燈", value: $lamps, in: 1...4)
            } footer: {
                Text("目前剩4盞。")
            }
            Section {
                Stepper("\(keys)把置物櫃鑰匙", value: $keys, in: 1...2).disabled(true)
            } footer: {
                Text("取件之後就不能改數量。")
            }
        }
    }
}

private struct StepperTyping: View {
    @State private var copies = 120
    @State private var posters = 8
    @FocusState private var isTyping: Bool

    var body: some View {
        Form {
            Section {
                Stepper(value: $copies, in: 1...500) {
                    // The field can be empty and wants an optional number, the stepper always has one.
                    NumberFieldRow("傳單", value: Binding($copies), in: 1...500, unit: "張")
                        .focused($isTyping)
                }
            } footer: {
                Text("一次最多印500張。")
            }
            Section {
                Stepper("\(posters)張海報", value: $posters, in: 1...20)
            }
        }
        .task { isTyping = true }
    }
}
