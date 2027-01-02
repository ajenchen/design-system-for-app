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

    struct Draft {
        var text = ""
        var photos: [String] = []
    }

    @Observable
    final class Talk {
        var answered: String?
        var drafts: [String?: Draft] = [:]
        /// Puts a photo into the draft that the field shows now, also later.
        @ObservationIgnored var add: (String) -> Void = { _ in }
        @ObservationIgnored var inField: Set<String> = []
    }

    private struct Answering: View {
        @Bindable var talk: Talk

        var body: some View {
            List { Text("鑰匙在東館櫃台。") }
                .replyThread(item: $talk.answered) { _ in Text("還需要帶什麼嗎？") }
                .safeAreaBar(edge: .bottom) {
                    let draft = Binding { [answered = talk.answered] in
                        talk.drafts[answered] ?? Draft()
                    } set: { [answered = talk.answered] in
                        talk.drafts[answered] = $0
                    }
                    CommentComposer(text: draft.text, isReply: talk.answered != nil) {} attachments: {
                        ForEach(draft.wrappedValue.photos, id: \.self) { photo in
                            Text(photo)
                                .onAppear { talk.inField.insert(photo) }
                                .onDisappear { talk.inField.remove(photo) }
                        }
                    }
                    .onChange(of: talk.answered) { talk.add = { draft.wrappedValue.photos.append($0) } }
                }
        }
    }

    /// Somebody goes back while letters are still composed, such as those of 注音. They are no new comment for everybody,
    /// also when the keyboard ends them later.
    func testLettersStayInTheirReply() throws {
        let talk = Talk(), shown = try Shown(Answering(talk: talk))
        defer { shown.close() }
        talk.answered = "1"
        func field() -> UITextView? { shown.all(UITextView.self).first(where: \.isFirstResponder) }
        XCTAssertTrue(Shown.waits { field() != nil }, "Nobody can write a reply")
        let view = try XCTUnwrap(field())
        view.insertText("帶")
        view.setMarkedText("ㄧㄢ", selectedRange: NSRange(location: 2, length: 0))
        XCTAssertTrue(Shown.waits { talk.drafts["1"]?.text.hasPrefix("帶") == true }, "\(talk.drafts)")
        talk.answered = nil
        XCTAssertTrue(Shown.waits { view.text == "" }, "The field still shows them")
        view.unmarkText()
        Shown.wait(0.5)
        XCTAssertEqual(talk.drafts[nil]?.text ?? "", "", "A new comment begins with letters of the reply")
        XCTAssertEqual(view.text, "", "The field shows them again")
        XCTAssertTrue(talk.drafts["1"]?.text.hasPrefix("帶") == true, "\(talk.drafts)")
    }

    /// Somebody sends a reply while letters are still composed. Nothing of it is left to be sent once more, also when the
    /// keyboard ends them later.
    func testSentLettersDoNotComeBack() throws {
        let talk = Talk(), shown = try Shown(Answering(talk: talk))
        defer { shown.close() }
        talk.answered = "1"
        func field() -> UITextView? { shown.all(UITextView.self).first(where: \.isFirstResponder) }
        XCTAssertTrue(Shown.waits { field() != nil }, "Nobody can write a reply")
        let view = try XCTUnwrap(field())
        view.insertText("帶")
        view.setMarkedText("ㄧㄢ", selectedRange: NSRange(location: 2, length: 0))
        XCTAssertTrue(Shown.waits { talk.drafts["1"]?.text == "帶ㄧㄢ" }, "\(talk.drafts)")
        XCTAssertNotNil(view.markedTextRange, "Nothing is composed, so this proves nothing")
        // As the example does when it sends.
        talk.drafts[talk.answered] = nil
        talk.answered = nil
        XCTAssertTrue(Shown.waits { view.text == "" }, "The field still shows them")
        view.unmarkText()
        Shown.wait(0.5)
        XCTAssertEqual(talk.drafts.values.map(\.text).joined(), "", "They can be sent once more")
        XCTAssertEqual(view.text, "", "The field shows them again")
    }

    /// The photos of a reply are no new comment for everybody either, also when one comes from iCloud after somebody has
    /// gone back.
    func testPhotosStayInTheirReply() throws {
        let talk = Talk(), shown = try Shown(Answering(talk: talk))
        defer { shown.close() }
        talk.answered = "1"
        Shown.wait(0.5)
        let add = talk.add
        add("屋頂")
        XCTAssertTrue(Shown.waits { talk.inField == ["屋頂"] }, "The field does not show it: \(talk.drafts)")
        talk.answered = nil
        XCTAssertTrue(Shown.waits { talk.inField.isEmpty }, "A new comment begins with the photo of the reply")
        add("樓梯")
        Shown.wait(0.5)
        XCTAssertEqual(talk.inField, [], "A new comment gets the photo that came late")
        XCTAssertEqual(talk.drafts["1"]?.photos, ["屋頂", "樓梯"])
        talk.answered = "1"
        XCTAssertTrue(Shown.waits { talk.inField == ["屋頂", "樓梯"] }, "The reply has lost them: \(talk.drafts)")
    }
}
