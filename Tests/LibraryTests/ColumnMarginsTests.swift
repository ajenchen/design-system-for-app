@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Which list `.columnMargins()` looks at, and what it takes for the margin of iOS.
@MainActor
final class ColumnMarginsTests: XCTestCase {
    private enum Side: String { case plain, cards, photos, color }

    private struct Half: View {
        let name: String
        let side: Side
        let places: Places

        var body: some View {
            switch side {
            case .plain: list(hasPhotos: false).listStyle(.plain)
            case .photos: list(hasPhotos: true).listStyle(.plain)
            case .cards: list(hasPhotos: false).listStyle(.insetGrouped)
            case .color: Color.gray
            }
        }

        private func list(hasPhotos: Bool) -> some View {
            List {
                Text("器材").frame(maxWidth: .infinity, alignment: .leading).told("\(name) text", to: places)
                if hasPhotos {
                    ForEach(0..<4) { number in
                        Color.teal.frame(height: 60).told("\(name) photo \(number)", to: places).listRowInsets(EdgeInsets())
                    }
                }
            }
            .columnMargins()
            .told("\(name) list", to: places)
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
        for name in places.frames.keys.sorted() {
            let place = places.frames[name] ?? .zero
            print("WAYS columns \(left)|\(right) \(name): \(place.minX) to \(place.maxX)")
        }
        return places.frames
    }

    private func assertSame(_ name: String, _ one: [String: CGRect], _ other: [String: CGRect], line: UInt = #line) throws {
        let (now, alone) = (try XCTUnwrap(one[name], line: line), try XCTUnwrap(other[name], line: line))
        XCTAssertEqual(now.minX, alone.minX, accuracy: 0.5, "\(name) begins", line: line)
        XCTAssertEqual(now.maxX, alone.maxX, accuracy: 0.5, "\(name) ends", line: line)
    }

    /// Two lists side by side stand as each of them does beside something else.
    func testEachListHasItsOwnMargins() throws {
        for (left, right) in [(Side.plain, Side.cards), (.cards, .plain)] {
            let both = try places(left, right)
            try assertSame("left text", both, try places(left, .color))
            try assertSame("right text", both, try places(.color, right))
        }
    }

    /// A photo that goes to both edges of its list does so in every list, and is not taken for what iOS does.
    func testPhotosReachTheEdges() throws {
        for (left, right, name) in [(Side.photos, Side.color, "left"), (.color, .photos, "right")] {
            let now = try places(left, right)
            let (list, photo) = (try XCTUnwrap(now["\(name) list"]), try XCTUnwrap(now["\(name) photo 0"]))
            XCTAssertEqual(photo.minX, list.minX, accuracy: 0.5, "\(name): the photo begins at the edge")
            XCTAssertEqual(photo.maxX, list.maxX, accuracy: 0.5, "\(name): the photo ends at the edge")
            let words = try places(left == .photos ? .plain : .color, right == .photos ? .plain : .color)
            try assertSame("\(name) text", now, words)
        }
    }
}
