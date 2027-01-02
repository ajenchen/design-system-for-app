@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: which rows without a link know in which list they stand, and what the rows of a list hear.
@MainActor
final class LinkTrialTests: XCTestCase {
    private enum Way: String, CaseIterable { case link, button, plain, stack, group, section, toggle }

    private struct Page: View {
        let way: Way
        let places: Places
        let hears: (Bool) -> Void

        var body: some View {
            NavigationStack {
                List(selection: .constant(Set([0]))) {
                    if way == .section { Section { row.tag(0) } } else { one.tag(0) }
                }
                .listStyle(.plain)
            }
        }

        @ViewBuilder private var one: some View {
            switch way {
            case .link: NavigationLink { Text("頁") } label: { row }
            case .button: Button {} label: { row }
            case .plain, .section: row
            case .stack: ZStack { row }
            case .group: Group { row }
            case .toggle: Toggle(isOn: .constant(true)) { row }
            }
        }

        private var row: some View {
            ItemRow("林以澄", subtitle: "可以多借兩天嗎？", isUnread: true) {
                Ground(hears: hears).told("picture", to: places)
            }
        }
    }

    private struct Ground: View {
        let hears: (Bool) -> Void
        @Environment(\.backgroundProminence) private var prominence

        var body: some View {
            Circle().frame(width: 40, height: 40)
                .onChange(of: prominence == .increased, initial: true) { hears($1) }
        }
    }

    func testTrialLinks() throws {
        for isWide in [false, true] {
            for way in Way.allCases {
                let places = Places()
                var heard: [Bool] = []
                let shown = try Shown(Page(way: way, places: places) { heard.append($0) })
                defer { shown.close() }
                if isWide { shown.window.traitOverrides.horizontalSizeClass = .regular }
                Shown.wait(1.2)
                let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
                let cell = try XCTUnwrap(list.visibleCells.first)
                let edge = cell.contentView.convert(cell.contentView.bounds, to: nil).minX
                let ground = cell.backgroundConfiguration?.resolvedBackgroundColor(for: cell.tintColor)
                let lines = Shown.all(UIView.self, in: list).filter { "\(type(of: $0))".contains("Separator") && !$0.isHidden }
                print("WAYS known \(way), wide \(isWide): picture \((places.frames["picture"]?.minX ?? -1) - edge), "
                    + "margin \(cell.contentView.layoutMargins.left), line \(lines.map { $0.convert($0.bounds, to: nil).minX - edge }), "
                    + "chosen \(cell.isSelected), ground \(ground.map(String.init(describing:)) ?? "none"), heard blue \(heard), "
                    + "height \(cell.bounds.height)")
            }
        }
    }
}
