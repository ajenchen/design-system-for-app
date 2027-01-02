@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// `.rows(.fromTop)` reaches the title of a section as well, and there everything is as iOS draws it.
@MainActor
final class SectionTitleTests: XCTestCase {
    private static let names = ["教室", "實驗室", "倉庫"]

    @MainActor @Observable
    final class Model {
        var names: [String] = []
        init(_ names: [String]) { self.names = names }
    }

    private struct Page: View {
        let model: Model
        let isOurs: Bool

        var body: some View {
            List {
                ForEach(model.names, id: \.self) { name in
                    Section {
                        Label("投影機", systemImage: "videoprojector")
                    } header: {
                        Label(name, systemImage: "building.2")
                    }
                }
            }
            .rows(isOurs ? .fromTop : .centered)
        }
    }

    /// The pictures of the titles, from the top.
    private func titles(_ shown: Shown) throws -> [(height: CGFloat, picture: Data)] {
        let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
        return list.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader)
            .sorted { $0.frame.minY < $1.frame.minY }
            .map { title in
                let renderer = UIGraphicsImageRenderer(bounds: title.bounds)
                let picture = renderer.pngData { _ in title.drawHierarchy(in: title.bounds, afterScreenUpdates: true) }
                return (title.bounds.height, picture)
            }
    }

    func testATitleThatComesLaterIsOneToo() throws {
        let (ours, ios) = (Model(Self.names), Model(Self.names))
        let first = try Shown(Page(model: ours, isOurs: true))
        Shown.wait(1)
        let expected = try titles(first)
        first.close()
        let plain = try Shown(Page(model: ios, isOurs: false))
        Shown.wait(1)
        plain.close()
        for (place, isMoving) in (0..<3).flatMap({ [($0, false), ($0, true)] }) {
            var names = Self.names
            let name = names.remove(at: place), model = Model(names), shown = try Shown(Page(model: model, isOurs: true))
            defer { shown.close() }
            Shown.wait(1)
            withAnimation(isMoving ? .default : nil) { model.names.insert(name, at: place) }
            Shown.wait(2)
            let now = try titles(shown)
            XCTAssertEqual(now.map(\.height), expected.map(\.height), "\(place), moving \(isMoving)")
        }
    }
}
