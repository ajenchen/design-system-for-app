import SwiftUI

public extension View {
    /// Shows the clear button of iOS at the end of a text field, while the person types in it and it is not empty.
    /// SwiftUI has no way to ask for it, so UIKit is asked. Rules: TextField.spec.md.
    func clearButton() -> some View {
        onBeginEditing { $0.clearButtonMode = .whileEditing }
    }
}

extension View {
    /// Does something with the text field in this place when somebody starts to edit it.
    func onBeginEditing(_ action: @escaping (UITextField) -> Void) -> some View {
        modifier(OnBeginEditing(action: action))
    }
}

private struct OnBeginEditing: ViewModifier {
    let action: (UITextField) -> Void

    @State private var place = UIView()

    func body(content: Content) -> some View {
        content
            .background { PlaceInWindow(view: place) }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) {
                guard let field = $0.object as? UITextField, isHere(field) else { return }
                action(field)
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
