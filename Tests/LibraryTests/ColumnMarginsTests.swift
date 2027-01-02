@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Which list `.columnMargins()` looks at.
@MainActor
final class ColumnMarginsTests: XCTestCase {
    private enum Side: String { case plain, cards, color }

    private struct Half: View {
        let name: String
        let side: Side
        let places: Places

        var body: some View {
            switch side {
            case .plain: list.listStyle(.plain)
            case .cards: list.listStyle(.insetGrouped)
            case .color: Color.gray
            }
        }

        private var list: some View {
            List {
                Text("器材").frame(maxWidth: .infinity, alignment: .leading).told("\(name) text", to: places)
            }
            .columnMargins()
        }
    }

    private func places(_ left: Side, _ right: Side) throws -> [String: CGRect] {
        let places = Places()
        let page = HStack(spacing: 0) {
            Half(name: "left", side: left, places: places)
            Half(name: "right", side: right, places: places)
        }
        let shown = try Shown(NavigationStack { page })
        Shown.wait(1.5)
        shown.close()
        return places.frames
    }

    private func assertSame(
        _ name: String, _ one: [String: CGRect], _ other: [String: CGRect], line: UInt = #line
    ) throws {
        let (now, alone) = (try XCTUnwrap(one[name], line: line), try XCTUnwrap(other[name], line: line))
        XCTAssertEqual(now.minX, alone.minX, accuracy: 0.5, "\(name) begins", line: line)
        XCTAssertEqual(now.maxX, alone.maxX, accuracy: 0.5, "\(name) ends", line: line)
    }

    /// Two lists side by side stand as each of them does beside something else.
    func testEachListHasItsOwnMargins() throws {
        for (left, right) in [(Side.plain, Side.cards), (.cards, .plain), (.plain, .plain), (.cards, .cards)] {
            let both = try places(left, right)
            try assertSame("left text", both, try places(left, .color))
            try assertSame("right text", both, try places(.color, right))
        }
    }

    /// A list in front of another, as a thread in front of its page, stands as it does without that.
    func testListInFrontOfAnotherHasItsOwnMargins() throws {
        for (behind, front) in [(Side.plain, Side.cards), (.cards, .plain)] {
            let places = Places()
            let page = HStack(spacing: 0) {
                Color.gray
                Half(name: "behind", side: behind, places: places)
                    .overlay { Half(name: "right", side: front, places: places) }
            }
            let shown = try Shown(NavigationStack { page })
            Shown.wait(1.5)
            shown.close()
            try assertSame("right text", places.frames, try self.places(.color, front))
        }
    }
}
