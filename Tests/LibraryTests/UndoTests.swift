@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// What can be taken back while something lies over the page.
@MainActor
final class UndoTests: XCTestCase {
    @MainActor @Observable
    final class Model {
        var undos: [Undo] = []
        var taken = 0
        var hasSheet = false
        var hasCover = false
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            NavigationStack {
                List { Text("投影機") }
                    .navigationTitle("喜好項目")
                    .undoButton($model.undos)
            }
            .sheet(isPresented: $model.hasSheet) { Text("借用規則") }
            .fullScreenCover(isPresented: $model.hasCover) { Text("借用規則") }
        }
    }

    func testNothingIsTakenBackOnACoveredPage() throws {
        for cover in [false, true] {
            let model = Model(), shown = try Shown(Page(model: model))
            defer { shown.close() }
            let (undo, name) = (try XCTUnwrap(shown.window.undoManager), cover ? "full screen" : "sheet")
            model.undos = [Undo("移除") { model.taken += 1 }]
            XCTAssertTrue(Shown.waits { undo.canUndo }, "\(name): iOS does not know what can be taken back")
            if cover { model.hasCover = true } else { model.hasSheet = true }
            Shown.wait(2)
            let listener = shown.window.rootViewController.flatMap { Shown.all(ShakeListener.Responder.self, in: $0.view).first }
            print("WAYS undo \(name): can undo \(undo.canUndo), in the window \(listener?.window != nil),",
                  "first responder \(listener?.isFirstResponder == true), dimmed \(listener?.tintAdjustmentMode == .dimmed)")
            XCTAssertFalse(undo.canUndo, "\(name): ⌘Z would change the page behind it")
            undo.undo()
            Shown.wait(0.5)
            XCTAssertEqual(model.taken, 0, "\(name): something was taken back behind it")
            model.hasCover = false
            model.hasSheet = false
            Shown.wait(2)
            print("WAYS undo \(name), closed: can undo \(undo.canUndo), left \(model.undos.count)")
            if model.taken == 0 { XCTAssertTrue(Shown.waits { undo.canUndo }, "\(name): it is offered again") }
        }
    }
}
