import AppDesignSystem
import AuthenticationServices
import SpecRecorder
import SwiftUI

enum SignInExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "ways": SignInSheet()
        case "email": SignInSheet(path: [.email], isWorking: true)
        case "code": SignInSheet(path: [.email, .code], code: "481920", codeError: CodeStep.wrongCode)
        default: MissingExample(id: id)
        }
    }
}

private enum Step { case email, code }

/// People can look around without an account. The sheet opens when they want to borrow something.
private struct SignInSheet: View {
    @State var path: [Step] = []
    @State var isWorking = false
    @State var code = ""
    @State var codeError: String?

    @State private var isShown = true
    @State private var email = "he@example.com"

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
        }
        .sheet(isPresented: $isShown) {
            NavigationStack(path: $path) {
                WaysToSignIn()
                    .navigationDestination(for: Step.self) { step in
                        switch step {
                        case .email:
                            EmailStep(email: $email, isWorking: isWorking) {
                                // What was written for the code before would stand on the next page.
                                (code, codeError) = ("", nil)
                                path.append(.code)
                            }
                        case .code: CodeStep(email: email, code: $code, error: $codeError)
                        }
                    }
            }
            .specSurface()
        }
    }
}

private struct WaysToSignIn: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WelcomePage("登入後才能借器材", message: "櫃台要知道是誰借走的，也才能在到期前提醒你。") {
            AppleButton(longestWay: email)
            NavigationLink(value: Step.email) { email }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close) { dismiss() }
            }
        }
    }

    private var email: some View { Label("使用電子郵件登入", systemImage: "envelope") }
}

/// The button of Apple takes whatever size it gets. A hidden one with the longest of the other ways makes it as high,
/// also when large text gives that one more lines.
private struct AppleButton<Way: View>: View {
    let longestWay: Way

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button {} label: { longestWay }
            .hidden()
            .overlay {
                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName, .email]
                } onCompletion: { _ in
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                // The corners of the buttons below, as Apple asks. SwiftUI has no setting for them.
                .clipShape(.capsule)
                // The style is read only when the button is made.
                .id(colorScheme)
            }
    }
}

/// The next page lies over this one, so the keyboard opens only the first time. Whoever comes back gets it from iOS.
private struct EmailStep: View {
    @Binding var email: String
    let isWorking: Bool
    let send: @MainActor () -> Void

    @State private var hasBegun = false
    @FocusState private var isWriting: Bool

    var body: some View {
        Form {
            Section {
                TextField("電子郵件", text: $email)
                    .accessibilityLabel("電子郵件")
                    .keyboardType(.emailAddress)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isWriting)
            } footer: {
                Text("會傳送6位數的驗證碼到這裡，不用另外記密碼。")
            }
        }
        .navigationTitle("使用電子郵件登入")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isWorking {
                    ProgressView().accessibilityLabel("傳送中⋯")
                } else {
                    Button("傳送驗證碼", systemImage: "checkmark", role: .confirm, action: send).disabled(email.isEmpty)
                }
            }
            .staysWithSymbols()
        }
        .task {
            guard !hasBegun else { return }
            hasBegun = true
            isWriting = true
        }
    }
}

private struct CodeStep: View {
    static let wrongCode = "驗證碼不正確。請檢查驗證碼，然後再試一次。"

    let email: String
    @Binding var code: String
    @Binding var error: String?

    @State private var isNew = false
    @FocusState private var isWriting: Bool

    var body: some View {
        Form {
            Section {
                TextField("6位數驗證碼", text: $code)
                    .accessibilityLabel("6位數驗證碼")
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .focused($isWriting)
                    .fieldError(error)
            } footer: {
                Text("\(isNew ? "新的驗證碼" : "驗證碼")已傳送到\(email)，10分鐘內有效。")
            }
            Section {
                Button("傳送新的驗證碼") {
                    isNew = true
                    // They belong to the code before.
                    code = ""
                    error = nil
                    isWriting = true
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("輸入驗證碼")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("登入", systemImage: "checkmark", role: .confirm) {
                    error = Self.wrongCode
                    isWriting = true
                }
                .disabled(code.count < 6)
            }
        }
        .task { isWriting = true }
    }
}
