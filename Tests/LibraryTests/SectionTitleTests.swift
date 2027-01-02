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
                        Label(name, systemImage: "building.2").background { LookingAround(name: name) }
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
        print("WAYS titles from the start: ours \(expected.map(\.height)), iOS \(try titles(plain).map(\.height))")
        plain.close()
        for (place, isMoving) in (0..<3).flatMap({ [($0, false), ($0, true)] }) {
            var names = Self.names
            let name = names.remove(at: place), model = Model(names), shown = try Shown(Page(model: model, isOurs: true))
            defer { shown.close() }
            Shown.wait(1)
            print("WAYS comes \(place), moving \(isMoving)")
            withAnimation(isMoving ? .default : nil) { model.names.insert(name, at: place) }
            Shown.wait(2)
            let now = try titles(shown)
            print("WAYS comes \(place), moving \(isMoving): \(now.map(\.height)),",
                  "same pictures \(zip(now, expected).map { $0.picture == $1.picture })")
            XCTAssertEqual(now.map(\.height), expected.map(\.height), "\(place), moving \(isMoving)")
        }
    }
}

/// Trial: says at several moments whether its list knows the title that it stands in.
private struct LookingAround: UIViewRepresentable {
    let name: String

    func makeUIView(context: Context) -> Looking { Looking(name: name) }
    func updateUIView(_ view: Looking, context: Context) {}

    final class Looking: UIView {
        private let name: String

        init(name: String) {
            self.name = name
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            look("at once")
            Task { [weak self] in
                self?.look("task")
                for time in [20, 100, 400] {
                    try? await Task.sleep(for: .milliseconds(time))
                    self?.look("\(time) later")
                }
            }
        }

        private func look(_ when: String) {
            guard let list = around(UICollectionView.self) else { return print("WAYS title \(name) \(when): no list") }
            let titles = list.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader)
            var view = superview, chain: [String] = []
            while let current = view, current !== list {
                if let part = current as? UICollectionReusableView {
                    let isCell = (part as? UICollectionViewCell).map { list.visibleCells.contains($0) }
                    chain.append("\(type(of: part)) \(part.reuseIdentifier ?? "-") row \(isCell.map { "\($0)" } ?? "no")")
                }
                view = current.superview
            }
            print("WAYS title \(name) \(when): found \(titles.contains { isDescendant(of: $0) }) of \(titles.count), \(chain)")
        }
    }
}
