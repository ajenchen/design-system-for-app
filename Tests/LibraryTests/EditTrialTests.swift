@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: how high a row is whose time goes when its list is edited, from the start or later, and one that scrolls in.
@MainActor
final class EditTrialTests: XCTestCase {
    @MainActor @Observable
    final class Model { var mode = EditMode.inactive }

    private struct Page: View {
        @Bindable var model: Model
        let isLink: Bool
        let isOurs: Bool

        var body: some View {
            NavigationStack {
                HStack(spacing: 0) {
                    List {
                        ForEach(0..<40) { number in
                            if isLink { NavigationLink { Text("頁") } label: { row } } else { row }
                        }
                        .onMove { _, _ in }
                    }
                    .environment(\.editMode, $model.mode)
                    .frame(width: 320)
                    Color.clear
                }
            }
        }

        @ViewBuilder private var row: some View {
            if isOurs {
                ItemRow("林以澄", value: "上午9:12", isUnread: true) { Circle().frame(width: 40, height: 40) } details: {
                    Text("可以多借兩天嗎？")
                }
            } else {
                HStack { Circle().frame(width: 40, height: 40); VStack { Text("林以澄"); Text("可以多借兩天嗎？") } }
            }
        }
    }

    func testTrialHeights() throws {
        for isOurs in [true, false] {
            for isLink in [true, false] {
                for isEarly in [true, false] {
                    let model = Model(), name = "\(isOurs ? "ours" : "iOS"), \(isLink ? "a link" : "no link"), \(isEarly ? "edited from the start" : "later")"
                    if isEarly { model.mode = .active }
                    let shown = try Shown(Page(model: model, isLink: isLink, isOurs: isOurs))
                    defer { shown.close() }
                    let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
                    say(name, "at once", list)
                    Shown.wait(1)
                    say(name, "after 1 s", list)
                    if !isEarly {
                        withAnimation { model.mode = .active }
                        Shown.wait(1.5)
                        say(name, "edited", list)
                    }
                    list.setContentOffset(CGPoint(x: 0, y: 1_200), animated: false)
                    Shown.wait(1)
                    say(name, "scrolled", list)
                    for cell in list.visibleCells { cell.invalidateIntrinsicContentSize() }
                    Shown.wait(0.7)
                    say(name, "asked again", list)
                }
            }
        }
    }

    private func say(_ name: String, _ moment: String, _ list: UICollectionView) {
        let rows = list.visibleCells.sorted { $0.frame.minY < $1.frame.minY }.prefix(4).map { cell in
            let readers = Shown.all(RowCellView.self, in: cell).map { "\($0.bounds.height)" }.joined(separator: " ")
            return "\(cell.bounds.height) (row \(readers), edited \(cell.configurationState.isEditing), marks \(cell.marks.count))"
        }
        print("WAYS height \(name), \(moment): \(rows.joined(separator: ", "))")
    }
}
