import SwiftUI

extension View {
    /// The number keys have none that closes them, and a form of iOS 27.3 that is not longer than its page keeps them
    /// when somebody scrolls. So 「完成」 stands above them. Rules: TextField.spec.md.
    func closableKeyboard(_ keys: UIKeyboardType) -> some View { modifier(ClosableKeyboard(keys: keys)) }
}

private struct ClosableKeyboard: ViewModifier {
    let keys: UIKeyboardType

    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .keyboardType(keys)
            .focused($isFocused)
            .toolbar {
                if isFocused {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button(word("完成"), systemImage: "checkmark", role: .confirm) { isFocused = false }
                    }
                }
            }
    }
}
