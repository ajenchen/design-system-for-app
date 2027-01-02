import SwiftUI

public extension Binding {
    /// Whether something is in a set, for a switch or an open group, which puts it in or takes it out. Rules: Toggle.spec.md.
    ///
    ///     Toggle(day, isOn: $chosen.holds(day))
    @MainActor
    func holds<Element: Hashable>(_ element: Element) -> Binding<Bool> where Value == Set<Element> {
        Binding<Bool> { wrappedValue.contains(element) } set: { isIn in
            if isIn { wrappedValue.insert(element) } else { wrappedValue.remove(element) }
        }
    }
}
