import AppDesignSystem
import SwiftUI

// Only a trial. Each page asks iOS one question, and TrialTests writes down the answer.

/// Is a field still one in a row that begins at the top, and who keeps the keyboard when the text gets larger?
struct TrialRows: View {
    @State private var words: [String: String] = [:]
    @State private var old: Int?
    @State private var new: Int?
    @State private var isLargest = false

    private func text(_ name: String) -> Binding<String> {
        Binding { words[name] ?? "" } set: { words[name] = $0 }
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("手寫") { TextField("手寫", text: text("手寫")) }
                LabeledContent("密碼") { SecureField("密碼", text: text("密碼")) }
            }
            .rows(.fromTop)
            Section {
                LabeledContent("系統") { TextField("系統", text: text("系統")) }
                OldNumberRow(title: "舊的", value: $old)
                NumberFieldRow("新的", value: $new)
            }
        }
        .toolbar { Button("換字級") { isLargest.toggle() } }
        .dynamicTypeSize(isLargest ? .accessibility5 : .large)
    }
}

/// As `NumberFieldRow` was.
private struct OldNumberRow: View {
    let title: String
    @Binding var value: Int?
    @Environment(\.dynamicTypeSize.isAccessibilitySize) private var isStacked

    private struct NameAbove: LabeledContentStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack(alignment: .leading) {
                configuration.label
                configuration.content
            }
        }
    }

    var body: some View {
        let row = LabeledContent(title) { TextField(title, value: $value, format: .number) }
        if isStacked { row.labeledContentStyle(NameAbove()) } else { row }
    }
}

/// Does a menu for several values stay open when its button gets the other ground? Does a picker tell of the same choice?
struct TrialMenus: View {
    @State private var chosen: [String: Set<String>] = [:]
    @State private var kind = "講座"
    @State private var told = 0

    private func toggles(_ menu: String) -> some View {
        ForEach(["天文", "木工"], id: \.self) { one in
            Toggle("\(menu)\(one)", isOn: Binding { chosen[menu]?.contains(one) == true } set: { isOn in
                if isOn { chosen[menu, default: []].insert(one) } else { chosen[menu]?.remove(one) }
            })
        }
        .menuActionDismissBehavior(.disabled)
    }

    private func value(_ menu: String) -> String? {
        guard let count = chosen[menu]?.count, count > 0 else { return nil }
        return "\(menu)\(count)個"
    }

    var body: some View {
        Form {
            Picker("種類", selection: Binding { kind } set: {
                kind = $0
                told += 1
            }) {
                ForEach(["講座", "展覽"], id: \.self) { Text($0) }
            }
            Text("說了\(told)次").accessibilityIdentifier("told")
        }
        .filterBar {
            FilterMenu("新的", value: value("新的")) { toggles("新的") }
            Menu { toggles("舊的") } label: { Text(value("舊的") ?? "舊的") }
                .modifier(OldGround(isOn: value("舊的") != nil))
                .accessibilityLabel("舊的")
            Menu { toggles("系統") } label: { Text(value("系統") ?? "系統") }
                .buttonStyle(.bordered)
                .accessibilityLabel("系統")
        }
    }
}

/// As `FilterBar` was.
private struct OldGround: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn { content.buttonStyle(.borderedProminent) } else { content.buttonStyle(.bordered) }
    }
}

/// What does a field do that is emptied while the letters in it are no character yet?
struct TrialZhuyin: View {
    /// Only what iOS has. The second one ends the writing before it sends.
    private let ways = ["甲", "乙"]
    @State private var texts: [String: String] = [:]
    @State private var draft = ""
    @State private var log: [String] = []

    var body: some View {
        Form {
            ForEach(ways, id: \.self) { way in
                HStack {
                    TextField(way, text: Binding { texts[way] ?? "" } set: {
                        log.append("\(way)寫「\($0)」")
                        texts[way] = $0
                    }, axis: .vertical)
                    Button("送出\(way)") {
                        if way == "乙" {
                            UIApplication.shared.sendAction(#selector(UIResponder.trialEndsWriting), to: nil, from: nil, for: nil)
                        }
                        log.append("\(way)送「\(texts[way] ?? "")」")
                        texts[way] = ""
                    }
                    .buttonStyle(.bordered)
                }
            }
            Text(log.joined(separator: "，")).accessibilityIdentifier("log")
        }
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: Binding { draft } set: {
                log.append("元件寫「\($0)」")
                draft = $0
            }) {
                log.append("元件送「\(draft)」")
                draft = ""
            }
        }
    }
}

private extension UIResponder {
    @objc func trialEndsWriting() { (self as? any UITextInput)?.unmarkText() }
}
