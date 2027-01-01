import UIKit

extension UIView {
    /// The nearest view of this kind that this one is in.
    func around<Kind: UIView>(_ kind: Kind.Type) -> Kind? {
        var view = superview
        while let current = view, !(current is Kind) { view = current.superview }
        return view as? Kind
    }
}
