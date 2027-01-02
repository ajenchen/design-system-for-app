import SwiftUI
import UIKit
import XCTest

/// A page on the display of a phone, for what only iOS can answer.
@MainActor
final class Shown {
    let window: UIWindow

    convenience init(_ page: some View) throws { try self.init(page: UIHostingController(rootView: page)) }

    init(page: UIViewController) throws {
        var scene: UIWindowScene?
        for _ in 0..<1000 where scene?.activationState != .foregroundActive {
            Self.wait(0.01)
            scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        }
        window = UIWindow(windowScene: try XCTUnwrap(scene))
        window.rootViewController = page
        window.makeKeyAndVisible()
        Self.wait(0.5)
    }

    /// Before the next test shows something.
    func close() {
        window.endEditing(true)
        window.isHidden = true
        window.rootViewController = nil
        Self.wait(0.2)
    }

    static func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: .now + seconds) }

    /// Waits until it is so, at most some seconds.
    static func waits(_ seconds: TimeInterval = 5, until isSo: () -> Bool) -> Bool {
        let end = Date.now + seconds
        while !isSo(), Date.now < end { wait(0.05) }
        return isSo()
    }

    /// The views of this kind, from the front of the tree to its end.
    func all<Kind: UIView>(_ kind: Kind.Type) -> [Kind] { Self.all(kind, in: window) }

    static func all<Kind: UIView>(_ kind: Kind.Type, in view: UIView) -> [Kind] {
        ((view as? Kind).map { [$0] } ?? []) + view.subviews.flatMap { all(kind, in: $0) }
    }
}

/// Where the parts of a page stand, as SwiftUI says it.
@MainActor
final class Places {
    var frames: [String: CGRect] = [:]
}

extension View {
    func told(_ name: String, to places: Places) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { places.frames[name] = $0 }
    }
}
