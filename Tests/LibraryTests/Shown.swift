import SwiftUI
import UIKit
import XCTest

/// A page on the display of a phone, for what only iOS can answer.
@MainActor
final class Shown {
    let window: UIWindow

    convenience init(_ page: some View) throws { try self.init(page: UIHostingController(rootView: page)) }

    init(page: UIViewController) throws {
        window = UIWindow(windowScene: try Self.scene())
        window.rootViewController = page
        window.makeKeyAndVisible()
        Self.wait(0.5)
    }

    private static func scene() throws -> UIWindowScene {
        func first() -> UIWindowScene? { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }
        XCTAssertTrue(waits { first()?.activationState == .foregroundActive }, "The app is not in front")
        return try XCTUnwrap(first())
    }

    /// Turns the phone. Turn it back before the next test.
    static func turn(sideways: Bool) throws {
        let scene = try Self.scene()
        // An iPad says no to every wish, also to stay as it is.
        guard scene.effectiveGeometry.interfaceOrientation.isLandscape != sideways else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: sideways ? .landscapeRight : .portrait)) { error in
            XCTFail("The phone does not turn: \(error)")
        }
        let hasTurned = waits { scene.effectiveGeometry.interfaceOrientation.isLandscape == sideways }
        XCTAssertTrue(hasTurned, "The phone has not turned")
        wait(0.5)
    }

    /// Before the next test shows something.
    func close() {
        window.endEditing(true)
        window.isHidden = true
        window.rootViewController = nil
        Self.wait(0.2)
    }

    static func wait(_ seconds: TimeInterval) { _ = waits(seconds) { false } }

    /// Waits until it is so. In steps, and not up to a time of the day: a Mac in the cloud can stand still for half a minute, and that
    /// is only one step then.
    static func waits(_ seconds: TimeInterval = 60, until isSo: () -> Bool) -> Bool {
        let step = 0.05
        var steps = (seconds / step).rounded(.up)
        while steps > 0, !isSo() {
            RunLoop.main.run(until: .now + step)
            steps -= 1
        }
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
