@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: what makes iOS paint the ground of chosen rows anew, and whether each of them hears it. A list beside another
/// page, because iOS fills chosen rows with its blue only there.
@MainActor
final class GroundTrialTests: XCTestCase {
    @MainActor @Observable
    final class Model {
        var chosen: Set<Int> = [0, 1, 2]
        var heard: [Int: RowCell] = [:]
        var note = ""
        /// How often iOS said that the focus has moved.
        var moved = 0
    }

    private struct Row: View {
        let model: Model
        let number: Int
        @State private var cell = RowCell()

        var body: some View {
            Text("第\(number)列").background { RowCellReader(cell: $cell) }
                .onChange(of: cell, initial: true) { model.heard[number] = cell }
        }
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            HStack(spacing: 0) {
                List(0..<4, id: \.self, selection: $model.chosen) { Row(model: model, number: $0) }
                    .environment(\.editMode, .constant(.active))
                    .frame(width: 300)
                TextField("備註", text: $model.note)
            }
        }
    }

    func testTrialGround() throws {
        for isWide in [false, true] {
            let model = Model(), shown = try Shown(Page(model: model))
            defer { shown.close() }
            if isWide { shown.window.traitOverrides.horizontalSizeClass = .regular }
            let center = NotificationCenter.default
            let focus = center.addObserver(forName: UIFocusSystem.didUpdateNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { model.moved += 1 }
            }
            defer { center.removeObserver(focus) }
            let field = try XCTUnwrap(shown.all(UITextField.self).first)
            let steps: [(String, () -> Void)] = [
                ("shown", {}),
                ("another window is in front", { shown.window.traitOverrides.activeAppearance = .inactive }),
                ("in front again", { shown.window.traitOverrides.activeAppearance = .active }),
                ("behind a question", { shown.window.tintAdjustmentMode = .dimmed }),
                ("after it", { shown.window.tintAdjustmentMode = .automatic }),
                ("somebody writes", { field.becomeFirstResponder() }),
                ("nobody writes", { field.resignFirstResponder() }),
            ]
            for (what, act) in steps {
                model.moved = 0
                act()
                Shown.wait(1)
                let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
                for number in 0..<4 {
                    guard let cell = list.cellForItem(at: IndexPath(item: number, section: 0)) else { continue }
                    let ground = cell.backgroundConfiguration?.resolvedBackgroundColor(for: cell.tintColor)
                    let (color, tint) = (ground?.resolvedColor(with: cell.traitCollection), cell.tintColor ?? .clear)
                    let heard = model.heard[number].map { "filled \($0.isFilled) dimmed \($0.isDimmed)" } ?? "nothing"
                    print("WAYS ground wide \(isWide), \(what), row \(number): \(color.map(String.init(describing:)) ?? "none"), tint \(tint), "
                        + "focus moved \(model.moved) times, heard \(heard)")
                }
            }
        }
    }
}
