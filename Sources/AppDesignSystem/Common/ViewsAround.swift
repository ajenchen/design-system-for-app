import UIKit

extension UIView {
    /// The nearest view of this kind that this one is in.
    func around<Kind: UIView>(_ kind: Kind.Type) -> Kind? {
        var view = superview
        while let current = view, !(current is Kind) { view = current.superview }
        return view as? Kind
    }
}

extension UIResponder {
    /// The view controller of the screen that this view is on.
    var controllerAround: UIViewController? {
        var responder = next
        while let current = responder, !(current is UIViewController) { responder = current.next }
        return responder as? UIViewController
    }
}
