@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Where a row begins, in a list that iOS lays out, and what it hears from that list.
@MainActor
final class RowInListTests: XCTestCase {
    private static let room: CGFloat = 26
    fileprivate static let picture: CGFloat = 40

    private struct Page: View {
        let isLink: Bool
        /// What the row keeps before it, or `nil` for what iOS gives.
        let margin: CGFloat?
        let places: Places

        var body: some View {
            NavigationStack {
                List {
                    ForEach([true, false], id: \.self) { isUnread in
                        if isLink {
                            NavigationLink { Text("頁") } label: { row(isUnread: isUnread) }
                        } else {
                            row(isUnread: isUnread)
                        }
                    }
                    .listRowInsets(.leading, margin)
                }
                .listStyle(.plain)
            }
        }

        private func row(isUnread: Bool) -> some View {
            ItemRow("林以澄", subtitle: "可以多借兩天嗎？", isUnread: isUnread) {
                Circle().frame(width: RowInListTests.picture, height: RowInListTests.picture).told("\(isUnread)", to: places)
            }
            .told("row", to: places)
        }
    }

    /// An iPhone keeps 16 before such a row, an iPad 20, and an iPhone Duo beside its camera nothing. What is in the row always
    /// begins at the same place, and the line of iOS below its words.
    func testRoomAndLineWhateverMarginIOSGives() throws {
        defer { try? Shown.turn(sideways: false) }
        var starts: Set<CGFloat> = []
        for (isSideways, margin) in [(false, nil), (false, 0), (true, nil)] as [(Bool, CGFloat?)] {
            try Shown.turn(sideways: isSideways)
            for isLink in [true, false] {
                let name = "\(isSideways ? "sideways" : "upright"), \(margin.map { "\($0) before it" } ?? "as iOS gives it"), "
                    + (isLink ? "a link" : "no link")
                let places = Places(), shown = try Shown(Page(isLink: isLink, margin: margin, places: places))
                defer { shown.close() }
                Shown.wait(1)
                let list = try XCTUnwrap(shown.all(UICollectionView.self).first, name)
                let content = try XCTUnwrap(list.visibleCells.first, name).contentView
                let edge = content.convert(content.bounds, to: nil).minX
                print("WAYS start \(name): row \((places.frames["row"]?.minX ?? -1) - edge), margins \(content.layoutMargins), edge \(edge), "
                    + "pictures \(places.frames.filter { $0.key != "row" }.values.map { $0.minX - edge }), lines \(linesOfIOS(in: list).map { $0.minX - edge })")
                starts.insert(try XCTUnwrap(places.frames["row"], name).minX - edge)
                for isUnread in [true, false] {
                    let place = try XCTUnwrap(places.frames["\(isUnread)"], name)
                    XCTAssertEqual(place.minX - edge, Self.room, accuracy: 0.5, "\(name), unread \(isUnread)")
                }
                let words = Self.room + Self.picture + RowMetrics.pictureToText, lines = linesOfIOS(in: list)
                XCTAssertFalse(lines.isEmpty, "\(name): no line")
                for line in lines { XCTAssertEqual(line.minX - edge, words, accuracy: 0.5, "\(name): the line") }
            }
        }
        XCTAssertGreaterThan(starts.count, 1, "Every row begins as far in, so this proves nothing: \(starts)")
    }

    private struct Editing: View {
        let isLink: Bool
        let places: Places
        let hears: (Int, Bool) -> Void

        var body: some View {
            NavigationStack {
                HStack(spacing: 0) {
                    List(selection: .constant(Set([0, 1]))) {
                        ForEach(0..<3) { number in
                            if isLink { NavigationLink { Text("頁") } label: { row(number) } } else { row(number) }
                        }
                        .onMove { _, _ in }
                    }
                    .environment(\.editMode, .constant(.active))
                    .frame(width: 320)
                    Color.clear
                }
            }
        }

        private func row(_ number: Int) -> some View {
            ItemRow("林以澄", value: "上午9:12", isUnread: number == 0) {
                if number == 0 { Circle().frame(width: 40, height: 40) } else if number == 1 { Image(systemName: "hammer") }
            } details: {
                Words { hears(number, $0) }.told("words \(number)", to: places)
            }
        }
    }

    private struct Words: View {
        let hears: (Bool) -> Void
        @Environment(\.backgroundProminence) private var prominence

        var body: some View {
            Text("可以多借兩天嗎？").onChange(of: prominence == .increased, initial: true) { hears($1) }
        }
    }

    /// A list takes a row that is no link apart before it makes the cell, and then nobody knows yet in which list it stands.
    func testRowIsTheSameWithoutALink() throws {
        var places: [[String: CGPoint]] = [], heard: [[Int: Bool]] = []
        for isLink in [true, false] {
            let told = Places()
            var hears: [Int: Bool] = [:]
            let shown = try Shown(Editing(isLink: isLink, places: told) { hears[$0] = $1 })
            defer { shown.close() }
            // Only there iOS fills what is chosen with its blue.
            shown.window.traitOverrides.horizontalSizeClass = .regular
            Shown.wait(1.5)
            var found = told.frames.mapValues(\.origin)
            let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
            for (number, cell) in list.visibleCells.sorted(by: { $0.frame.minY < $1.frame.minY }).enumerated() {
                found["row \(number)"] = CGPoint(x: cell.frame.minX, y: cell.frame.minY)
                found["end of row \(number)"] = CGPoint(x: cell.frame.maxX, y: cell.frame.maxY)
                let marks = RowAccessoryView.accessories(of: cell).sorted { $0.center.x < $1.center.x }
                for (index, mark) in marks.enumerated() {
                    found["mark \(index) of row \(number)"] = cell.convert(mark.center, to: nil)
                }
            }
            for (number, line) in linesOfIOS(in: list).enumerated() { found["line \(number)"] = line.origin }
            print("WAYS \(isLink ? "a link" : "no link"): blue \(hears), \(found.sorted { $0.key < $1.key })")
            places.append(found)
            heard.append(hears)
        }
        XCTAssertTrue(places[0].keys.contains("mark 0 of row 0"), "Nothing stands beside a link: \(places[0].keys.sorted())")
        XCTAssertEqual(places[0].keys.sorted(), places[1].keys.sorted())
        for (name, place) in places[0] {
            guard let other = places[1][name] else { continue }
            XCTAssertEqual(other.x, place.x, accuracy: 0.5, "\(name), from the left")
            XCTAssertEqual(other.y, place.y, accuracy: 0.5, "\(name), from the top")
        }
        XCTAssertEqual(heard[1], heard[0], "Which rows hear that their ground is blue")
    }

    /// What iOS draws between the rows, from top to bottom.
    private func linesOfIOS(in list: UIView) -> [CGRect] {
        Shown.all(UIView.self, in: list).filter { "\(type(of: $0))".contains("Separator") && !$0.isHidden }
            .map { $0.convert($0.bounds, to: nil) }.sorted { $0.minY < $1.minY }
    }
}
