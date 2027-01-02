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

    /// Only the arrow of a link gives the note more room, and a note below it ends where one without an arrow does. So it is
    /// too when something takes room beside the list.
    func testNoteEndsInTheSamePlaceWithAnArrow() throws {
        let sides: [(Edge.Set, String)] = [([], "nothing"), (.trailing, "the end"), (.leading, "the start")]
        for (taken, name) in sides {
            let places = Places(), page = UIHostingController(rootView: Page(places: places))
            page.additionalSafeAreaInsets.left = taken == .leading ? 84 : 0
            page.additionalSafeAreaInsets.right = taken == .trailing ? 84 : 0
            let shown = try Shown(page: page)
            defer { shown.close() }
            Shown.wait(1)
            let end = { (part: String) in try XCTUnwrap(places.frames[part], "\(name) taken: \(part)").maxX }
            XCTAssertGreaterThan(try end("row"), try end("link") + 10, "\(name) taken: no arrow, so this proves nothing")
            XCTAssertEqual(try end("row note"), try end("row"), accuracy: 0.5, "\(name) taken: a note without an arrow")
            XCTAssertEqual(try end("link note"), try end("row"), accuracy: 0.5, "\(name) taken: a note below an arrow")
        }
    }

    /// An iPhone Duo keeps 20 on one side of a row and nothing on the side of its camera, and no iPhone does so. What is free
    /// there is no arrow, and takes nothing from the room of one.
    func testRoomOfArrowWhateverTheMargins() {
        for (left, right) in [(16, 16), (20, 0), (0, 20)] as [(CGFloat, CGFloat)] {
            for arrow in [0, 25] as [CGFloat] {
                let content = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 60)), row = RowCellView()
                content.layoutMargins = UIEdgeInsets(top: 0, left: left, bottom: 0, right: right)
                row.line = 20
                row.frame = CGRect(x: left, y: 0, width: 320 - left - right - arrow, height: 60)
                content.addSubview(row)
                let name = "\(left) before the row, \(right) after it, an arrow of \(arrow)"
                XCTAssertEqual(row.roomOfArrow(in: content), arrow, accuracy: 0.1, name)
            }
        }
    }
}
