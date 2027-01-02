@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: what is chosen in a list that is being edited, before and after the iPhone is turned. First only iOS, then our rows.
@MainActor
final class SelectionTurnTrialTests: XCTestCase {
    private enum Kind: String, CaseIterable {
        /// Nothing but iOS: words, and words in a link.
        case ios, iosLinks
        /// iOS with `.rows(.fromTop)`, and then with our rows as well.
        case iosFromTop, ours
    }

    @MainActor @Observable
    final class Model {
        var chosen: Set<Int> = []
        var editMode = EditMode.active
        var told: [String] = []
    }

    private struct Page: View {
        let kind: Kind
        @Bindable var model: Model
        @Environment(\.horizontalSizeClass) private var width

        var body: some View {
            NavigationStack {
                styled.navigationTitle("器材").navigationBarTitleDisplayMode(.inline)
            }
            .onChange(of: width, initial: true) { model.told.append("width \(width == .regular ? "regular" : "compact")") }
            .onChange(of: model.chosen) { model.told.append("chosen \(model.chosen.sorted())") }
        }

        @ViewBuilder private var styled: some View {
            let list = List(selection: $model.chosen) { ForEach(0..<6, id: \.self) { row($0) } }
                .environment(\.editMode, $model.editMode)
                .listStyle(.plain)
            switch kind {
            case .ios, .iosLinks: list
            case .iosFromTop, .ours: list.rows(.fromTop)
            }
        }

        @ViewBuilder private func row(_ number: Int) -> some View {
            switch kind {
            case .ios, .iosFromTop: Text("投影機 \(number)")
            case .iosLinks: NavigationLink(value: number) { Text("投影機 \(number)") }
            case .ours: ItemRow("投影機 \(number)", subtitle: "活動中心") { Avatar(.symbol("leaf"), shape: .thing) }
            }
        }
    }

    private func turn(_ shown: Shown, to orientation: UIInterfaceOrientationMask) {
        shown.window.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: orientation)) { print("WAYS turn: \($0)") }
        Shown.wait(2)
    }

    private func tell(_ when: String, _ shown: Shown, _ model: Model, _ before: UICollectionView?) -> UICollectionView? {
        let list = shown.all(UICollectionView.self).first
        let cells = list?.visibleCells ?? []
        print("WAYS chosen \(when): \(model.chosen.sorted()), of the list \(list?.indexPathsForSelectedItems?.map(\.item).sorted() ?? []),",
              "cells \(cells.filter(\.isSelected).count), edited \(cells.filter(\.configurationState.isEditing).count) of \(cells.count),",
              "window \(shown.window.bounds.size), same list \(before == nil || before === list), told \(model.told)")
        model.told = []
        return list
    }

    func testWhatStaysChosen() throws {
        for kind in Kind.allCases {
            for way in ["by the app", "in the list"] {
                let model = Model(), shown = try Shown(Page(kind: kind, model: model))
                defer { shown.close() }
                turn(shown, to: .portrait)
                let name = "\(kind) \(way)"
                let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
                if way == "by the app" {
                    model.chosen = [1, 3]
                } else {
                    for item in [1, 3] {
                        let place = IndexPath(item: item, section: 0)
                        guard list.delegate?.collectionView?(list, shouldSelectItemAt: place) != false else {
                            print("WAYS chosen \(name): iOS lets nobody choose \(item)")
                            continue
                        }
                        list.selectItem(at: place, animated: false, scrollPosition: [])
                        list.delegate?.collectionView?(list, didSelectItemAt: place)
                    }
                }
                Shown.wait(0.7)
                _ = tell("\(name), before", shown, model, nil)
                turn(shown, to: .landscapeRight)
                _ = tell("\(name), turned", shown, model, list)
                turn(shown, to: .portrait)
                _ = tell("\(name), turned back", shown, model, list)
                // Only what iOS says about the width, without a turn.
                model.chosen = [1, 3]
                Shown.wait(0.5)
                shown.window.traitOverrides.horizontalSizeClass = .regular
                Shown.wait(1)
                _ = tell("\(name), said to be wide", shown, model, list)
                shown.window.traitOverrides.horizontalSizeClass = .compact
                Shown.wait(1)
                _ = tell("\(name), said to be narrow", shown, model, list)
            }
        }
    }
}
