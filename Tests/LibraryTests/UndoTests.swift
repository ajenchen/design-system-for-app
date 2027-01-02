@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// What can be taken back while something lies over the page.
@MainActor
final class UndoTests: XCTestCase {
    enum Above: CaseIterable {
        case sheet, fullScreen, popover
        /// The page below it can still be used, and so can its button.
        case sheetBesideThePage
    }

    @MainActor @Observable
    final class Model {
        var undos: [Undo] = []
        var taken = 0
        var above: Above?
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            NavigationStack {
                List {
                    Text("投影機")
                        .popover(isPresented: shows(.popover)) { Text("借用規則").presentationCompactAdaptation(.popover) }
                }
                .navigationTitle("喜好項目")
                .undoButton($model.undos)
            }
            .sheet(isPresented: shows(.sheet)) { Text("借用規則") }
            .fullScreenCover(isPresented: shows(.fullScreen)) { Text("借用規則") }
            .background {
                Color.clear.sheet(isPresented: shows(.sheetBesideThePage)) {
                    Text("借用規則").presentationDetents([.medium]).presentationBackgroundInteraction(.enabled)
                }
            }
        }

        private func shows(_ above: Above) -> Binding<Bool> {
            Binding { model.above == above } set: { if !$0 { model.above = nil } }
        }
    }

    func testNothingIsTakenBackOnACoveredPage() throws {
        for above in Above.allCases {
            let model = Model(), shown = try Shown(Page(model: model))
            defer { shown.close() }
            let undo = try XCTUnwrap(shown.window.undoManager), isCovered = above != .sheetBesideThePage
            model.undos = [Undo("移除") { model.taken += 1 }]
            XCTAssertTrue(Shown.waits { undo.canUndo }, "\(above): iOS does not know what can be taken back")
            model.above = above
            Shown.wait(2)
            XCTAssertTrue(try hasOpened(in: shown), "\(above): not open")
            XCTAssertEqual(undo.canUndo, !isCovered, "\(above): whether iOS can take something back on the page below it")
            undo.undo()
            Shown.wait(0.5)
            XCTAssertEqual(model.taken, isCovered ? 0 : 1, "\(above): how often something was taken back below it")
            model.above = nil
            Shown.wait(2)
            XCTAssertFalse(try hasOpened(in: shown), "\(above): not closed")
            XCTAssertEqual(undo.canUndo, isCovered, "\(above): whether it is offered again")
        }
    }

    /// Whether something is presented by the page on the display, or by one inside it.
    private func hasOpened(in shown: Shown) throws -> Bool {
        func isBelow(_ page: UIViewController) -> Bool {
            page.presentedViewController != nil || page.children.contains(where: isBelow)
        }
        return try isBelow(XCTUnwrap(shown.window.rootViewController))
    }
}
