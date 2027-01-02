@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// A field that grows in what scrolls.
@MainActor
final class StaysInSightTests: XCTestCase {
    /// A page that always goes back, as one does that the app scrolls itself.
    private final class GoesBack: UIScrollView, UIScrollViewDelegate {
        private(set) var ways = 0

        override func setContentOffset(_ offset: CGPoint, animated: Bool) {
            super.setContentOffset(offset, animated: animated)
            if animated { ways += 1 }
        }

        func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { contentOffset = .zero }
    }

    func testDoesNotScrollForEver() throws {
        let page = UIViewController(), shown = try Shown(page: page)
        defer { shown.close() }
        let list = GoesBack(frame: CGRect(x: 0, y: 100, width: 300, height: 200))
        list.delegate = list
        list.contentSize = CGSize(width: 300, height: 1_500)
        let row = UICollectionViewCell(frame: CGRect(x: 0, y: 900, width: 300, height: 60))
        let text = UITextView(frame: row.bounds), sight = StaysInSight.SightView()
        sight.frame = row.bounds
        row.addSubview(sight)
        row.addSubview(text)
        list.addSubview(row)
        page.view.addSubview(list)
        XCTAssertTrue(text.becomeFirstResponder(), "Nobody can write")
        XCTAssertTrue(Shown.waits { list.ways > 0 }, "It never scrolls")
        Shown.wait(5)
        let before = list.ways
        Shown.wait(3)
        print("WAYS sight: \(before) times after 5 seconds, \(list.ways) after 8")
        XCTAssertEqual(list.ways, before, "It scrolls for ever")
    }

    @MainActor @Observable
    final class Page {
        var width: CGFloat = 150
        var height: CGFloat = 0
    }

    private enum Kind: String, CaseIterable { case ios, ours, limitInside, limitOutside }

    private struct Field: View {
        let page: Page
        let kind: Kind
        @State private var text = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人"

        var body: some View {
            ScrollView {
                let field = TextField("說明", text: $text, axis: .vertical)
                Group {
                    switch kind {
                    case .ios: field
                    case .ours: field.staysInSight()
                    case .limitInside: field.lineLimit(1...8).staysInSight()
                    case .limitOutside: field.staysInSight().lineLimit(1...2)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { page.height = $0 }
                .frame(width: page.width)
            }
        }
    }

    func testIsAsHighAsItsWordsInAnotherWidth() throws {
        var heights: [Kind: [CGFloat]] = [:]
        for kind in Kind.allCases {
            let page = Page(), shown = try Shown(Field(page: page, kind: kind))
            Shown.wait(1.5)
            let narrow = page.height
            page.width = 350
            Shown.wait(1.5)
            let wide = page.height
            shown.close()
            let fresh = Page()
            fresh.width = 350
            let again = try Shown(Field(page: fresh, kind: kind))
            Shown.wait(1.5)
            heights[kind] = [narrow, wide, fresh.height]
            again.close()
            print("WAYS lines \(kind): narrow \(narrow), then wide \(wide), wide from the start \(fresh.height)")
        }
        for kind in [Kind.ours, .limitInside] {
            let (wide, fresh) = (heights[kind]?[1] ?? 0, heights[kind]?[2] ?? -1)
            XCTAssertEqual(wide, fresh, accuracy: 1, "\(kind): the lines it needed before")
        }
    }
}
