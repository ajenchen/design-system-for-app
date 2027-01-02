@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Where the parts of a comment stay while it is sent, and where a thread stands while somebody answers.
@MainActor
final class CommentTests: XCTestCase {
    /// The menu comes when a comment has arrived. The time stays where it was, and without a menu it is at the end.
    func testTimeStaysWhenTheCommentArrives() throws {
        let arrived = try startOfTime(.posted), atTheEnd = try startOfTime(.posted, hasMenu: false)
        XCTAssertGreaterThan(atTheEnd, arrived + 10, "The menu takes no room, so this proves nothing")
        XCTAssertEqual(try startOfTime(.sending), arrived, accuracy: 1.5, "With a menu")
        XCTAssertEqual(try startOfTime(.sending, hasMenu: false), atTheEnd, accuracy: 1.5, "Without one")
    }

    private func startOfTime(_ status: CommentStatus, hasMenu: Bool = true) throws -> CGFloat {
        let places = Places(), author = PersonItem(id: "1", name: "許家禾")
        let date = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let page = List {
            Group {
                if hasMenu {
                    Comment("我帶延長線。", by: author, at: date, status: status) { Button("拷貝") {} }
                } else {
                    Comment("我帶延長線。", by: author, at: date, status: status)
                }
            }
            .told("row", to: places)
        }
        let shown = try Shown(page)
        defer { shown.close() }
        Shown.wait(1)
        // The first line, behind the avatar.
        let row = try XCTUnwrap(places.frames["row"]), before = Avatar.Size.row.diameter + RowMetrics.pictureToText
        let line = CGRect(x: row.minX + before, y: row.minY, width: row.width - before, height: 18).integral
        let inked = try inkedColumns(of: shown.window, in: line)
        // The widest gap is the one between the name and the time.
        let gap = try XCTUnwrap(zip(inked, inked.dropFirst()).max { $0.1 - $0.0 < $1.1 - $1.0 })
        return line.minX + CGFloat(gap.1)
    }

    private func inkedColumns(of window: UIWindow, in place: CGRect) throws -> [Int] {
        let format = UIGraphicsImageRendererFormat(), width = Int(place.width), height = Int(place.height)
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: place.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds.offsetBy(dx: -place.minX, dy: -place.minY), afterScreenUpdates: true)
        }
        var grey = [UInt8](repeating: 255, count: width * height)
        let context = CGContext(
            data: &grey, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        )
        let drawn = try XCTUnwrap(picture.cgImage)
        try XCTUnwrap(context).draw(drawn, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (0..<width).filter { x in (0..<height).contains { grey[$0 * width + x] < 200 } }
    }

    private struct Answered: View {
        let isPlain: Bool
        let places: Places

        var body: some View {
            HStack(spacing: 0) {
                Color.gray
                page.replyThread(item: .constant(Optional("1"))) { _ in words("thread") }
            }
        }

        @ViewBuilder private var page: some View {
            if isPlain { list.listStyle(.plain) } else { list }
        }

        private var list: some View { List { words("page") }.columnMargins() }

        private func words(_ name: String) -> some View {
            Text("器材").frame(maxWidth: .infinity, alignment: .leading).told(name, to: places)
        }
    }

    /// The thread in front of a page that has something beside it stands where the cards of that page do, also when the
    /// rows of the page have no cards.
    func testThreadStandsWhereTheCardsOfItsPageDo() throws {
        let cards = try places(isPlain: false), page = try XCTUnwrap(cards["page"])
        for (frames, name) in [(cards, "cards"), (try places(isPlain: true), "rows without cards")] {
            let thread = try XCTUnwrap(frames["thread"], name)
            XCTAssertEqual(thread.minX, page.minX, accuracy: 0.5, "In front of \(name) it begins")
            XCTAssertEqual(thread.maxX, page.maxX, accuracy: 0.5, "In front of \(name) it ends")
        }
    }

    private func places(isPlain: Bool) throws -> [String: CGRect] {
        let places = Places(), shown = try Shown(NavigationStack { Answered(isPlain: isPlain, places: places) })
        Shown.wait(1.5)
        shown.close()
        return places.frames
    }
}
