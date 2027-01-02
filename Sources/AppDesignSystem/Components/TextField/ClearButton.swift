import SwiftUI

public extension View {
    /// Shows the clear button of iOS at the end of a text field, while the person types in it and it is not empty.
    /// SwiftUI has no way to ask for it, so UIKit is asked. Rules: TextField.spec.md.
    func clearButton() -> some View {
        modifier(ClearButton())
    }
}

/// Asks the text field in this place when somebody starts to edit it.
private struct ClearButton: ViewModifier {
    @State private var place = UIView()

    func body(content: Content) -> some View {
        content
            .background { PlaceInWindow(view: place) }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) {
                guard let field = $0.object as? UITextField, isHere(field) else { return }
                ButtonTrace.say("begins \(field.text?.count ?? 0), turning \(ButtonTrace.isTurning)")
                field.clearButtonMode = .whileEditing
                ButtonTrace.follow(field)
            }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidChangeNotification)) {
                guard let field = $0.object as? UITextField, isHere(field) else { return }
                ButtonTrace.say("changed \(field.text?.count ?? 0)")
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { _ in
                ButtonTrace.say("keyboard did")
            }
    }

    /// Every row hears of every field.
    private func isHere(_ field: UITextField) -> Bool {
        let middle = field.convert(CGPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil)
        return field.page === place.page && place.convert(place.bounds, to: nil).contains(middle)
    }
}

/// An empty view of UIKit, to compare its place with that of a field that UIKit tells about.
private struct PlaceInWindow: UIViewRepresentable {
    let view: UIView

    func makeUIView(context: Context) -> UIView {
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

private extension UIView {
    /// What stands directly in the window: one view for each sheet, and one for what is behind them.
    var page: UIView? {
        sequence(first: self as UIView) { $0.superview }.first { $0.superview is UIWindow }
    }
}

@MainActor
enum ButtonTrace {
    static let began = Date.now
    static var lines: [String] = []

    static func say(_ line: String) {
        lines.append(String(format: "%.2f ", Date.now.timeIntervalSince(began)) + line)
        window?.accessibilityIdentifier = lines.suffix(70).joined(separator: " | ")
    }

    static var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }

    static var isTurning: Bool { window?.rootViewController?.transitionCoordinator != nil }

    static func follow(_ field: UITextField) {
        Task {
            var last = ""
            for _ in 0..<300 {
                let now = state(field)
                if now != last { say(now) }
                last = now
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private static func state(_ field: UITextField) -> String {
        func buttons(_ view: UIView) -> [UIView] {
            view.subviews.flatMap { ($0 is UIButton ? [$0] : []) + buttons($0) }
        }
        let all = buttons(field).map { button in
            var views: [String] = [], view: UIView? = button
            while let one = view, one !== field {
                let shown = one.layer.presentation()?.opacity ?? -1
                views.append("\(type(of: one)) a\(one.alpha) s\(shown) h\(one.isHidden) \(one.frame.integral) \(one.layer.animationKeys() ?? [])")
                view = one.superview
            }
            let picture = (button as? UIButton)?.imageView
            let drawn = "contents \(picture?.layer.contents != nil) \(picture?.frame ?? .null) tint \(button.tintColor.map { "\($0.cgColor.components ?? [])" } ?? "-")"
            return views.joined(separator: " < ") + " image \(picture?.image?.size ?? .zero) a\(picture?.alpha ?? -1) h\(picture?.isHidden ?? true) \(drawn)"
        }
        return "mode \(field.clearButtonMode.rawValue) editing \(field.isEditing) \(field.frame.integral) \(all)"
    }
}
