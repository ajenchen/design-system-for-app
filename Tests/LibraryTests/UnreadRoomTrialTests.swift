@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: a row that learns only from its cell how much room it has before it, and whether the line of iOS follows.
@MainActor
final class UnreadRoomTrialTests: XCTestCase {
    fileprivate enum Way: String, CaseIterable {
        /// Our row as it is.
        case ours
        /// The room comes a moment later. Then the same, and something else that could make iOS look at the line again.
        case late, lateIdentity, lateHeight, lateConfiguration, lateSize, lateBoth, lateLayout
        /// Nothing before the room is known.
        case after
        /// A view of UIKit that says how wide it is when it is asked.
        case asked
    }

    private struct Page: View {
        let way: Way
        let taken: Edge.Set
        let isLink: Bool
        let places: Places

        var body: some View {
            NavigationStack {
                List {
                    ForEach(0..<3, id: \.self) { number in
                        if isLink { NavigationLink { Text("頁") } label: { row(number) } } else { row(number) }
                    }
                }
                .listStyle(.plain)
                .safeAreaPadding(taken, 84)
            }
        }

        @ViewBuilder private func row(_ number: Int) -> some View {
            if way == .ours {
                ItemRow("林以澄", subtitle: "可以多借兩天嗎？", isUnread: number == 0) { picture(number) }
            } else {
                let words = HStack(spacing: 8) { picture(number); Text("林以澄").told("words \(number)", to: places) }
                // Nobody guesses right at first, so the line shows whether iOS looks at it again.
                switch way {
                case .asked: HStack(spacing: 0) { Asked(); words }
                default: words.modifier(Late(way: way))
                }
            }
        }

        private func picture(_ number: Int) -> some View {
            Circle().fill(.teal).frame(width: 40, height: 40).told("picture \(number)", to: places)
        }
    }

    private struct Late: ViewModifier {
        let way: Way
        @State private var margin: CGFloat?

        func body(content: Content) -> some View {
            let missing = max(0, room - (margin ?? room))
            Group {
                switch way {
                case .lateIdentity: content.padding(.leading, missing).id(margin)
                case .lateHeight: content.padding(.leading, missing).padding(.bottom, margin == nil ? 0 : 1)
                case .after: if margin == nil { Color.clear.frame(height: 1) } else { content.padding(.leading, missing) }
                default: content.padding(.leading, missing)
                }
            }
            .background { SystemReader(read: placeInCell, changed: { margin = $0 }) }
            .background { if let margin { Nudge(way: way, margin: margin) } }
        }
    }

    /// What UIKit has for a cell whose content is another one now.
    private struct Nudge: UIViewRepresentable {
        let way: Way
        let margin: CGFloat

        func makeUIView(context: Context) -> UIView { UIView() }

        func updateUIView(_ view: UIView, context: Context) {
            Task {
                // The row stands at its new place first.
                try? await Task.sleep(for: .milliseconds(50))
                guard let cell = view.around(UICollectionViewCell.self) else { return }
                if [.lateConfiguration, .lateBoth].contains(way) { cell.setNeedsUpdateConfiguration() }
                if [.lateSize, .lateBoth].contains(way) { cell.invalidateIntrinsicContentSize() }
                if way == .lateLayout { cell.around(UICollectionView.self)?.collectionViewLayout.invalidateLayout() }
            }
        }
    }

    private struct Asked: UIViewRepresentable {
        func makeUIView(context: Context) -> Spacer { Spacer() }
        func updateUIView(_ view: Spacer, context: Context) {}
        func sizeThatFits(_ proposal: ProposedViewSize, uiView: Spacer, context: Context) -> CGSize? {
            CGSize(width: uiView.missing, height: 1)
        }

        final class Spacer: UIView {
            var missing: CGFloat {
                let margin = placeInCell(self)
                print("WAYS room asked: \(margin.map { "\($0)" } ?? "no cell yet")")
                return max(0, room - (margin ?? room))
            }

            override func didMoveToWindow() {
                super.didMoveToWindow()
                invalidateIntrinsicContentSize()
            }

            override func layoutSubviews() {
                super.layoutSubviews()
                invalidateIntrinsicContentSize()
            }
        }
    }

    func testWhetherTheLineFollows() throws {
        let sides: [(Edge.Set, String)] = [([], "nothing"), (.trailing, "the end"), (.leading, "the start")]
        for way in Way.allCases {
            for (taken, side) in sides {
                for isLink in [false, true] {
                    let places = Places()
                    let shown = try Shown(Page(way: way, taken: taken, isLink: isLink, places: places))
                    defer { shown.close() }
                    Shown.wait(1.5)
                    let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
                    let lines = Shown.all(UIView.self, in: list).filter { "\(type(of: $0))".contains("Separator") && !$0.isHidden }
                        .map { $0.convert($0.bounds, to: nil) }.sorted { $0.minY < $1.minY }
                    let cell = list.visibleCells.min { $0.frame.minY < $1.frame.minY }
                    let edge = cell.map { $0.contentView.convert($0.contentView.bounds, to: nil).minX } ?? -1
                    print("WAYS room \(way)\(isLink ? " link" : ""), \(side) taken: edge \(edge),",
                          "margin \(cell?.contentView.layoutMargins.left ?? -1), picture \(places.frames["picture 0"]?.minX ?? -1),",
                          "words \(places.frames["words 0"]?.minX ?? -1), lines \(lines.map(\.minX)),",
                          "heights \(list.visibleCells.map(\.bounds.height))")
                }
            }
        }
    }
}

private let room: CGFloat = 26

/// How far from the edge of its cell this view begins, without the room that it makes itself.
@MainActor private func placeInCell(_ view: UIView) -> CGFloat? {
    guard let cell = view.around(UICollectionViewCell.self), view.bounds.height > 0 else { return nil }
    return view.convert(view.bounds, to: cell.contentView).minX
}
