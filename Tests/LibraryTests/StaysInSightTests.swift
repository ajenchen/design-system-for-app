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
        XCTAssertEqual(list.ways, before, "It scrolls for ever")
    }
}
