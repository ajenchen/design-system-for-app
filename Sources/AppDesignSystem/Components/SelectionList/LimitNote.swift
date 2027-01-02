import SwiftUI

extension View {
    /// How many can be chosen, above the title, as iOS says it where photos are chosen: `peoplepicker-ios-photos`.
    func limitNote(_ most: String?) -> some View {
        background {
            if let most { NavigationPrompt(text: most).accessibilityHidden(true) }
        }
    }
}

/// `UINavigationItem.prompt`, the line above the title of a navigation bar. SwiftUI has no modifier for it.
private struct NavigationPrompt: UIViewControllerRepresentable {
    let text: String

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) { controller.text = text }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) { controller.item?.prompt = nil }

    final class Controller: UIViewController {
        var text: String? { didSet { item?.prompt = text } }
        private(set) weak var item: UINavigationItem?

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            let page = sequence(first: self as UIViewController, next: \.parent)
                .first { $0.parent is UINavigationController }
            item = page?.navigationItem
            item?.prompt = text
        }
    }
}
