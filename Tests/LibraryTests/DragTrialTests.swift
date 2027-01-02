@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: the third row goes to the top, as the grip of iOS does it, with rows of iOS alone and with ours.
@MainActor
final class DragTrialTests: XCTestCase {
    @MainActor @Observable
    final class Model { var mode = EditMode.inactive }

    private struct Page: View {
        @Bindable var model: Model
        let kind: String

        var body: some View { DragPage(kind, mode: $model.mode) }
    }

    func testOurs() throws { try drags("ours") }
    func testIOS() throws { try drags("ios") }
    func testIOSChanging() throws { try drags("iosChanging") }
    func testIOSHeight() throws { try drags("iosHeight") }
    func testNoReader() throws { try drags("noReader") }
    func testNoMarks() throws { try drags("noMarks") }
    func testNoGrip() throws { try drags("noGrip") }
    func testNoHeight() throws { try drags("noHeight") }
    func testNoArrow() throws { try drags("noArrow") }

    private func drags(_ kind: String) throws {
        var counts: [String: Int] = [:]
        for go in 1...20 {
            let what = try drag(kind)
            counts[what, default: 0] += 1
            print("WAYS drag \(kind) \(go): \(what)")
            guard what != "moved" || go == 1 else { continue }
            for line in DragPage.notes { print("WAYS drag   \(line.prefix(1_500))") }
        }
        print("WAYS drag all of \(kind): \(counts)")
    }

    private func drag(_ kind: String) throws -> String {
        let model = Model(), shown = try Shown(Page(model: model, kind: kind))
        defer { shown.close() }
        withAnimation { model.mode = .active }
        Shown.wait(1.2)
        let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
        func heights() -> [CGFloat] {
            (0..<3).map { list.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))?.frame.height ?? 0 }
        }
        let before = heights()
        let cell = try XCTUnwrap(list.cellForItem(at: IndexPath(item: 2, section: 0)))
        let top = try XCTUnwrap(list.cellForItem(at: IndexPath(item: 0, section: 0))).frame.minY
        let (center, way) = (cell.center, top + 10 - cell.frame.minY - 38)
        var problem: String?
        func act(_ name: String, _ act: () -> Void) {
            guard problem == nil, let exception = exceptionIn(act) else { return }
            problem = "stopped at \(name): \(exception.reason ?? "")"
        }
        act("begin") { if !list.beginInteractiveMovementForItem(at: IndexPath(item: 2, section: 0)) { problem = "not taken" } }
        Shown.wait(0.6)
        // 250 points in a second, as the finger.
        let steps = Int(abs(way) / 250 * 60)
        for step in 1...steps {
            act("step \(step)") {
                list.updateInteractiveMovementTargetPosition(
                    CGPoint(x: center.x, y: center.y + way * CGFloat(step) / CGFloat(steps))
                )
            }
            Shown.wait(1.0 / 60)
        }
        Shown.wait(0.6)
        act("end") { list.endInteractiveMovement() }
        Shown.wait(1)
        if let problem { return problem }
        let after = heights()
        func isSame(_ others: [CGFloat]) -> Bool { zip(after, others).allSatisfy { abs($0 - $1) < 6 } }
        var isStill = true
        for cell in list.visibleCells {
            guard let path = list.indexPath(for: cell), let place = list.layoutAttributesForItem(at: path) else { isStill = false; continue }
            if abs(place.frame.minY - cell.frame.minY) > 1 { isStill = false }
        }
        if isStill, isSame([before[2], before[0], before[1]]) { return "moved" }
        return "\(isStill && isSame(before) ? "stays" : "other") \(after), still \(isStill)"
    }
}
