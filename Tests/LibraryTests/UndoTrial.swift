@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Temporary, and judges nothing: what a step says while a page is drawn and in an action, and what iOS is told, when.
@MainActor
final class UndoTrial: XCTestCase {
    private struct Asking: View {
        @Bindable var model: UndoTests.Model

        var body: some View {
            let _ = UndoTrial.tell("while drawn: \(UndoTrial.steps(model))")
            NavigationStack {
                List(model.things) { Text($0.id) }.navigationTitle("喜好項目").undoButton($model.undos)
            }
            .onChange(of: model.names) { UndoTrial.tell("in an action: \(UndoTrial.steps(model))") }
        }
    }

    private static let start = Date()

    private static func tell(_ what: String) {
        print("UNDOTRIAL \(String(format: "%.3f", Date().timeIntervalSince(start))) \(what)")
    }

    private static func steps(_ model: UndoTests.Model) -> String {
        "\(model.names), take back \(model.undos.next?.name ?? "-"), again \(model.undos.nextAgain?.name ?? "-")"
    }

    private static func state(_ manager: UndoManager) -> String {
        let back = manager.canUndo ? "'\(manager.undoActionName)'" : "-"
        let again = manager.canRedo ? "'\(manager.redoActionName)'" : "-"
        return "undo \(back), redo \(again), level \(manager.groupingLevel)"
    }

    func testTrial() throws {
        let model = UndoTests.Model("甲乙丙"), shown = try Shown(Asking(model: model))
        defer { shown.close() }
        let iOS = try XCTUnwrap(shown.window.undoManager)
        let page = shown.window.rootViewController?.undoManager
        Self.tell("undo manager of the window \(ObjectIdentifier(iOS)), of its page \(page.map { "\(ObjectIdentifier($0))" } ?? "nil")")
        var heard: [any NSObjectProtocol] = []
        let names: [Notification.Name] = [
            .NSUndoManagerDidOpenUndoGroup, .NSUndoManagerDidCloseUndoGroup, .NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange,
        ]
        for name in names {
            heard.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in
                MainActor.assumeIsolated { UndoTrial.tell("hears \(name.rawValue): \(UndoTrial.state(iOS))") }
            })
        }
        let acts: [(String, () -> Void)] = [
            ("opened", {}), ("removed", { model.remove("乙") }), ("iOS took it back", { iOS.undo() }),
            ("iOS did it again", { iOS.redo() }), ("the button took it back", { model.undos.takeBackLast() }),
        ]
        for (what, act) in acts {
            act()
            Self.tell("\(what): \(Self.steps(model)); \(Self.state(iOS))")
            for _ in 0..<3 {
                Shown.wait(0.1)
                Self.tell("\(what), later: \(Self.steps(model)); \(Self.state(iOS))")
            }
        }
        for one in heard { NotificationCenter.default.removeObserver(one) }
    }
}
