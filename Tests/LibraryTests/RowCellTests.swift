@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// What a row learns from the cell that iOS puts around it.
@MainActor
final class RowCellTests: XCTestCase {
    private struct Page: View {
        let places: Places

        var body: some View {
            NavigationStack {
                List {
                    row("row")
                    NavigationLink { Text("星空觀察社") } label: { row("link") }
                }
                .listStyle(.plain)
            }
        }

        private func row(_ name: String) -> some View {
            RowStack(.fromTop) {
                Text("星空觀察社").rowPart(.name)
                // As wide as a note can be.
                Color.clear.frame(height: 20).told("\(name) note", to: places).rowPart(.note)
            }
            .told(name, to: places)
        }
    }

    /// Only the arrow of a link gives the note more room, and a note below it ends where one without an arrow does. So it
    /// is when the cell has the same margin on both sides, and when it has none at the end or none at the start.
    func testNoteEndsInTheSamePlaceWithAnArrow() throws {
        let sides: [(Edge.Set, String)] = [([], "nothing"), (.trailing, "the end"), (.leading, "the start")]
        for (taken, name) in sides {
            let places = Places(), page = UIHostingController(rootView: Page(places: places))
            // Where something takes room beside the list, as the camera of an iPhone Duo does, rows without a card have no
            // margin of their own. They keep it beside what SwiftUI adds with `safeAreaPadding`.
            page.additionalSafeAreaInsets.left = taken == .leading ? 84 : 0
            page.additionalSafeAreaInsets.right = taken == .trailing ? 84 : 0
            let shown = try Shown(page: page)
            defer { shown.close() }
            Shown.wait(1)
            let cell = try XCTUnwrap(shown.all(UICollectionView.self).first?.visibleCells.first, "\(name) taken")
            let margins = cell.contentView.layoutMargins
            XCTAssertEqual(margins.left > 0, taken != .leading, "\(name) taken: \(margins), so this proves nothing")
            XCTAssertEqual(margins.right > 0, taken != .trailing, "\(name) taken: \(margins), so this proves nothing")
            let end = { (part: String) in try XCTUnwrap(places.frames[part], "\(name) taken: \(part)").maxX }
            XCTAssertGreaterThan(try end("row"), try end("link") + 10, "\(name) taken: no arrow, so this proves nothing")
            XCTAssertEqual(try end("row note"), try end("row"), accuracy: 0.5, "\(name) taken: a note without an arrow")
            XCTAssertEqual(try end("link note"), try end("row"), accuracy: 0.5, "\(name) taken: a note below an arrow")
        }
    }
}
