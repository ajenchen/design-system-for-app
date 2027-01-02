@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: what takes the margin from the rows of a plain list, as on the side of the camera of an iPhone Duo.
@MainActor
final class RowMarginsTrialTests: XCTestCase {
    private enum Way: String, CaseIterable {
        case nothing, paddingAround, paddingInside, page, container, sectionMargins, sectionOfThree
    }

    private struct Page: View {
        let way: Way

        var body: some View {
            NavigationStack {
                switch way {
                case .paddingInside: list.safeAreaPadding(.leading, 84)
                case .sectionMargins: list.listSectionMargins(.leading, 0)
                default: list
                }
            }
        }

        private var list: some View {
            List {
                Section { row }.listSectionMargins(.leading, way == .sectionOfThree ? 0 : nil)
            }
            .listStyle(.plain)
        }

        @ViewBuilder private var row: some View {
            Text("星空觀察社")
            NavigationLink { Text("頁") } label: { Text("星空觀察社") }
        }
    }

    func testTrialMargins() throws {
        for way in Way.allCases {
            let page: UIViewController = if way == .paddingAround {
                UIHostingController(rootView: Page(way: way).safeAreaPadding(.leading, 84))
            } else {
                UIHostingController(rootView: Page(way: way))
            }
            var root = page
            if way == .page { page.additionalSafeAreaInsets.left = 84 }
            if way == .container {
                root = UIViewController()
                root.addChild(page)
                root.view.addSubview(page.view)
                page.view.frame = root.view.bounds
                page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                page.didMove(toParent: root)
                root.additionalSafeAreaInsets.left = 84
            }
            let shown = try Shown(page: root)
            defer { shown.close() }
            Shown.wait(1)
            guard let list = shown.all(UICollectionView.self).first else { print("WAYS margins \(way): no list"); continue }
            print("WAYS margins \(way): list \(list.frame), safe \(list.safeAreaInsets), inset \(list.adjustedContentInset), margins \(list.layoutMargins)")
            for cell in list.visibleCells.sorted(by: { $0.frame.minY < $1.frame.minY }) {
                let content = cell.contentView
                print("WAYS margins \(way):   cell \(cell.frame), content \(content.frame), margins \(content.layoutMargins), safe \(content.safeAreaInsets), "
                    + "cell margins \(cell.layoutMargins)")
            }
        }
    }
}
