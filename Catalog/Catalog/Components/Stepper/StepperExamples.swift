import AppDesignSystem
import SwiftUI

enum StepperExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "value": StepperValue()
        case "typing": StepperTyping()
        default: MissingExample(id: id)
        }
    }
}

private struct StepperValue: View {
    @State private var days = 3
    @State private var people = 30
    @State private var minutes = 90

    var body: some View {
        Form {
            Section("借用") {
                Stepper("借\(days)天", value: $days, in: 1...14)
            }
            Section {
                Stepper("\(people)人參加", value: $people, in: 1...30)
                Stepper("每場\(minutes)分鐘", value: $minutes, in: 30...180, step: 15)
            } header: {
                Text("工作坊")
            } footer: {
                Text("教室最多坐30人。")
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
        .scrollDismissesKeyboard(.immediately)
        .task { isTyping = true }
    }
}
