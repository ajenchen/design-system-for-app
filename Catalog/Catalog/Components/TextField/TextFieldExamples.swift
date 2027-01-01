import AppDesignSystem
import SwiftUI
import UIKit

enum TextFieldExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "names": NamesAndPrompts()
        case "errors": FieldErrors()
        case "units": FieldUnits()
        case "password": FieldPassword()
        case "longest": FieldLongest()
        case "ios": TextOfSystem()
        case "probe-plain": Form { ProbeText().frame(height: 200) }
        case "probe-automatic", "probe-immediately", "probe-always", "probe-long", "probe-interactively", "probe-middle", "probe-bar":
            ProbeForm(id: id)
        default: MissingExample(id: id)
        }
    }
}

private struct NamesAndPrompts: View {
    @State private var workshop = ""
    @State private var name = "許家禾"
    @State private var email = ""
    @State private var wantsMessages = false
    @State private var phone = ""

    var body: some View {
        Form {
            Section {
                NameField("活動名稱", text: $workshop)
            }
            Section {
                TextFieldRow("聯絡人", text: $name, prompt: "必填")
                    .textContentType(.name)
                TextFieldRow("電子郵件", text: $email, prompt: "name@example.com")
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("聯絡方式")
            } footer: {
                Text("活動有變動時，會寄信到這裡。")
            }
            Section {
                Toggle("也傳簡訊給我", isOn: $wantsMessages.animation())
                if wantsMessages {
                    TextFieldRow("手機", text: $phone, prompt: "必填")
                        .keyboardType(.phonePad)
                }
            } footer: {
                if let missing { Text(missing) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("送出", systemImage: "checkmark", role: .confirm) {}
                    .disabled(missing != nil)
            }
        }
    }

    private var missing: String? {
        wantsMessages
            ? whatIsMissing(["活動名稱": workshop, "聯絡人": name, "電子郵件": email, "手機": phone])
            : whatIsMissing(["活動名稱": workshop, "聯絡人": name, "電子郵件": email])
    }
}

/// Says under a form why it cannot be sent yet.
private func whatIsMissing(_ fields: KeyValuePairs<String, String>) -> String? {
    let missing = fields.filter { $0.value.isEmpty }.map { $0.key }
    return missing.isEmpty ? nil : "還缺\(missing.joined(separator: "、"))，填好才能送出。"
}

private struct FieldErrors: View {
    private enum Field: CaseIterable { case name, email }

    @State private var name = "許家禾"
    @State private var email = "he.example.com"
    @State private var session = "週六上午"
    @State private var errors: [Field: String] = [:]
    @FocusState private var focus: Field?

    var body: some View {
        Form {
            Section {
                TextFieldRow("姓名", text: $name, prompt: "必填")
                    .focused($focus, equals: .name)
                    .fieldError(errors[.name])
                TextFieldRow("電子郵件", text: $email, prompt: "name@example.com")
                    .focused($focus, equals: .email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .fieldError(errors[.email])
                Picker("場次", selection: $session) {
                    ForEach(["週六上午", "週六下午"], id: \.self) { Text($0) }
                }
            } footer: {
                if let missing { Text(missing) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("送出", systemImage: "checkmark", role: .confirm, action: send)
                    .disabled(missing != nil)
            }
        }
        // Leaving a field checks it.
        .onChange(of: focus) { left, _ in
            if let left { errors[left] = problem(left) }
        }
        .task { send() }
    }

    private var missing: String? { whatIsMissing(["姓名": name, "電子郵件": email]) }

    private func send() {
        for field in Field.allCases { errors[field] = problem(field) }
        focus = Field.allCases.first { errors[$0] != nil }
    }

    /// Nothing about an empty field: that is said under the form.
    private func problem(_ field: Field) -> String? {
        switch field {
        case .name: name.count == 1 ? "請寫全名，現場會核對。" : nil
        case .email: email.isEmpty || email.contains("@") ? nil : "電子郵件少了@，例如he@example.com。"
        }
    }
}

private struct FieldUnits: View {
    @State private var seats: Int? = 36
    @State private var weight: Decimal? = 2.5
    @State private var deposit: Int? = 1500
    @FocusState private var isTypingDeposit: Bool

    var body: some View {
        Form {
            NumberFieldRow("名額", value: $seats, in: 1...30, unit: "人")
            NumberFieldRow("押金", value: $deposit, unit: "元")
                .focused($isTypingDeposit)
            NumberFieldRow("重量", value: $weight, unit: "公斤", prompt: "選填")
        }
        .task { isTypingDeposit = true }
    }
}

private struct FieldPassword: View {
    @State private var password = "lantern-in-the-garden"
    @State private var repeated = ""

    var body: some View {
        Form {
            Section {
                LabeledContent("新密碼") {
                    SecureField("新密碼", text: $password, prompt: Text("必填"))
                        .textContentType(.newPassword)
                }
                LabeledContent("再輸入一次") {
                    SecureField("再輸入一次", text: $repeated, prompt: Text("必填"))
                        .textContentType(.newPassword)
                }
            } footer: {
                Text("至少12個字，可以用一句只有你知道的話。")
            }
        }
    }
}

/// Names, texts, units and errors that do not fit in one line.
private struct FieldLongest: View {
    @State private var name = "河堤社區共學木工與舊物修復互助小組"
    @State private var place = ""
    @State private var area: Decimal? = 1234567.25
    @State private var deposit: Int? = 1_234_567_890

    var body: some View {
        Form {
            TextFieldRow("負責借用和歸還器材的小組名稱", text: $name, prompt: "必填")
                .fieldError("名稱跟另一個小組一樣。請在後面加上活動地點，例如「河堤社區共學木工小組（舊碼頭）」，借用的人才分得出來。")
            TextFieldRow("集合地點", text: $place, prompt: "寫得出門牌最好，例如河堤路二段18號後門")
            NumberFieldRow("需要遮雨棚的戶外場地面積", value: $area, unit: "平方公尺")
            NumberFieldRow("押金", value: $deposit, in: 0...1_000_000, unit: "元（含來回運費）")
        }
    }
}

/// Text in a form of iOS, without anything of ours. TextField, TextEditor, RichText and the chosen people of a
/// `PeoplePicker` are measured on it.
private struct TextOfSystem: View {
    @State private var discount = 0.25
    @State private var purpose = ""

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading) {
                    LabeledContent("折扣") {
                        TextField("折扣", value: $discount, format: .percent)
                            .keyboardType(.numberPad)
                            .accessibilityIdentifier("percent")
                    }
                    Text("會員才有折扣。").font(.footnote)
                }
                FieldOfSystem()
                TextField("用途", text: $purpose, prompt: Text("借用的人要知道什麼"))
                    .accessibilityIdentifier("prompt")
            } footer: {
                Text("最多30人。")
            }
            Section {
                HStack {
                    Button("天文") {}
                    Button("露營") {}
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } footer: {
                Text("會出現在活動清單上。")
            }
            Section {} footer: {
                Label("請先登入會員。", systemImage: "exclamationmark.circle")
            }
        }
    }
}

/// The clear button of UIKit, which SwiftUI cannot switch on.
private struct FieldOfSystem: UIViewRepresentable {
    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.text = "屋頂菜園"
        field.accessibilityIdentifier = "clearing"
        field.clearButtonMode = .always
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {}
}

private struct ProbeForm: View {
    let id: String
    @State private var number = 25
    @FocusState private var isFocused: Bool
    @State private var facts = ""
    @State private var phases: [String] = []

    var body: some View {
        switch id {
        case "probe-immediately": form.scrollDismissesKeyboard(.immediately)
        case "probe-always": form.scrollBounceBehavior(.always)
        case "probe-interactively": form.scrollDismissesKeyboard(.interactively)
        case "probe-bar":
            form.toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成", systemImage: "checkmark", role: .confirm) { isFocused = false }
                }
            }
        default: form
        }
    }

    private var form: some View {
        Form {
            Section {
                TextField("折扣", value: $number, format: .number)
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("percent")
                    .focused($isFocused)
            } footer: {
                Text("最多30人。")
            }
            Section {
                Text(phases.joined(separator: " ")).font(.caption).accessibilityIdentifier("phases")
                Text(facts).font(.caption).accessibilityIdentifier("facts")
            }
            if id == "probe-middle" { ForEach(0..<5) { Text("第\($0)列") } }
            if id == "probe-long" { ForEach(0..<30) { Text("第\($0)列") } }
        }
        .onScrollPhaseChange { _, new, context in
            phases.append("\(new)@\(Int(context.geometry.contentOffset.y))")
        }
        .task {
            while !Task.isCancelled {
                let now = Self.read()
                if now != facts { facts = now }
                try? await Task.sleep(for: .seconds(0.5))
            }
        }
    }

    private static func read() -> String {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard let list = windows.compactMap({ find(in: $0) }).first else { return "no list" }
        return "always \(list.alwaysBounceVertical) bounces \(list.bounces) mode \(list.keyboardDismissMode.rawValue)"
            + " content \(Int(list.contentSize.height)) inset \(list.adjustedContentInset) bounds \(list.bounds)"
    }

    private static func find(in view: UIView) -> UICollectionView? {
        if let list = view as? UICollectionView { return list }
        return view.subviews.lazy.compactMap { find(in: $0) }.first
    }
}

private struct ProbeText: UIViewRepresentable {
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.font = .preferredFont(forTextStyle: .body)
        view.accessibilityIdentifier = "plain"
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {}
}
