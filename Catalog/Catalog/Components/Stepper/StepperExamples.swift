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
            Section {
                ForEach(TrialRow.Way.allCases, id: \.self) { way in
                    Stepper(value: $posters, in: 1...500) { TrialRow(title: "\(way.rawValue)鈕", way: way) }
                }
                Stepper(value: $posters, in: 1...500) { NumberFieldRow("辛鈕", value: Binding($copies)) }
                    .accessibilityLabel("辛鈕")
            }
            Section {
                NumberFieldRow("傳單列", value: Binding($copies), unit: "張")
                ForEach(TrialRow.Way.allCases, id: \.self) { way in
                    TrialRow(title: "\(way.rawValue)列", way: way)
                }
            }
        }
        // The name stands above the field from here on. All rows exist at once, also those below the screen.
        .dynamicTypeSize(DynamicTypeSize.accessibility1...)
        .frame(height: 9000)
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .task { isTyping = true }
    }
}

/// Only a trial: several ways to write the name above the field, to hear what each of them says.
private struct TrialRow: View {
    enum Way: String, CaseIterable {
        /// `LabeledContent` with a style of its own.
        case style = "甲"
        /// The field has only the name that it is made with.
        case hidden = "乙"
        /// A pair, and the field has the name besides.
        case pairAndName = "丙"
        /// The name says nothing.
        case silent = "丁"
        /// The field is made without a name and gets one.
        case nameOnce = "戊"
        /// Nothing at all.
        case plain = "己"
        /// The name belongs to the field, and the row is one that contains others.
        case contains = "庚"
    }

    let title: String
    let way: Way
    @State private var number = 36
    @Namespace private var names

    private var field: some View {
        TextField(title, value: $number, format: .number, prompt: nil).keyboardType(.numberPad)
    }

    var body: some View {
        switch way {
        case .style:
            LabeledContent(title) { field }.labeledContentStyle(NameAbove())
        case .hidden:
            column(Text(title).accessibilityHidden(true), field)
        case .pairAndName:
            column(
                Text(title).accessibilityLabeledPair(role: .label, id: title, in: names),
                field.accessibilityLabel(title).accessibilityLabeledPair(role: .content, id: title, in: names)
            )
        case .silent:
            column(Text(title).accessibilityLabel(Text(verbatim: "")), field.accessibilityLabel(title))
        case .nameOnce:
            column(
                Text(title).accessibilityHidden(true),
                TextField("", value: $number, format: .number, prompt: nil).keyboardType(.numberPad)
                    .accessibilityLabel(title)
            )
        case .plain:
            column(Text(title), field)
        case .contains:
            column(Text(title).accessibilityHidden(true), field.accessibilityLabel(title))
                .accessibilityElement(children: .contain)
        }
    }

    private func column(_ name: some View, _ field: some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            name
            field
        }
    }
}

private struct NameAbove: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            configuration.label
            configuration.content
        }
    }
}
