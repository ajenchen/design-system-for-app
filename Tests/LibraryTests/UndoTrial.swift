@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Temporary, and judges nothing: who stops `undo()` of iOS, in which way it goes, and what each kind of binding says.
@MainActor
final class UndoTrial: XCTestCase {
    private struct Page: View {
        @Bindable var model: UndoTests.Model

        var body: some View {
            NavigationStack {
                List(model.things) { Text($0.id) }.navigationTitle("喜好項目").undoButton($model.undos)
            }
        }
    }

    private func state(_ manager: UndoManager) -> String {
        let back = manager.canUndo ? "'\(manager.undoActionName)'" : "-"
        let again = manager.canRedo ? "'\(manager.redoActionName)'" : "-"
        return "undo \(back) redo \(again) level \(manager.groupingLevel)"
    }

    func testTrialWays() throws {
        for way in UndoWay.Way.allCases {
            for pause in [0.2, 1.2] { try steps(way, pause: pause) }
        }
        UndoWay.way = .asItIs
        UndoWay.tells = false
    }

    /// The steps of `testIOSTakesBackAndDoesAgain`. With a longer pause no row moves any more when the next step comes.
    private func steps(_ way: UndoWay.Way, pause: TimeInterval) throws {
        UndoWay.way = way
        UndoWay.tells = false
        let model = UndoTests.Model("甲乙丙丁"), shown = try Shown(Page(model: model))
        defer { shown.close() }
        let iOS = try XCTUnwrap(shown.window.undoManager)
        var heard: [any NSObjectProtocol] = []
        let names: [Notification.Name] = [
            .NSUndoManagerDidOpenUndoGroup, .NSUndoManagerDidCloseUndoGroup, .NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange,
        ]
        for name in names {
            heard.append(NotificationCenter.default.addObserver(forName: name, object: iOS, queue: nil) { _ in
                MainActor.assumeIsolated { UndoWay.tell("hears \(name.rawValue), level \(iOS.groupingLevel)") }
            })
        }
        UndoWay.tells = true
        let steps: [(what: String, act: () -> Void, expected: [String])] = [
            ("removed 乙", { model.remove("乙") }, ["甲丙丁", "移除乙", ""]),
            ("removed 丙", { model.remove("丙") }, ["甲丁", "移除丙", ""]),
            ("iOS undo", { iOS.undo() }, ["甲丙丁", "移除乙", "移除丙"]),
            ("the button", { model.undos.takeBackLast() }, ["甲乙丙丁", "", "移除乙"]),
            ("iOS redo", { iOS.redo() }, ["甲丙丁", "移除乙", "移除丙"]),
            ("iOS redo once more", { iOS.redo() }, ["甲丁", "移除丙", ""]),
            ("iOS undo once more", { iOS.undo() }, ["甲丙丁", "移除乙", "移除丙"]),
            ("removed 丁", { model.remove("丁") }, ["甲丙", "移除丁", ""]),
            ("iOS redo of nothing", { iOS.redo() }, ["甲丙", "移除丁", ""]),
            ("marked 丙", { model.mark("丙") }, ["甲丙", "標示", ""]),
            ("deleted for good", { model.things.removeLast() }, ["甲", "移除丁", ""]),
        ]
        var wrong = 0
        for step in steps {
            UndoWay.tell("STEP \(step.what), before: \(state(iOS))")
            if let exception = exceptionIn(step.act) {
                UndoWay.tell("STOPPED in \(step.what): \(exception.reason ?? "")")
                UndoWay.tellWhere(exception.callStackSymbols)
                print("UNDOTRIAL RESULT \(way.rawValue), pause \(pause): STOPPED in \(step.what)")
                heard.forEach { NotificationCenter.default.removeObserver($0) }
                return
            }
            Shown.wait(pause)
            let now = [model.names, iOS.canUndo ? iOS.undoActionName : "", iOS.canRedo ? iOS.redoActionName : ""]
            if now != step.expected { wrong += 1 }
            UndoWay.tell("\(now == step.expected ? "right" : "WRONG") \(step.what): \(now), \(state(iOS))")
        }
        print("UNDOTRIAL RESULT \(way.rawValue), pause \(pause): \(wrong) wrong")
        heard.forEach { NotificationCenter.default.removeObserver($0) }
    }

    @MainActor
    private final class Kept {
        var reads: [(what: String, read: @MainActor () -> String)] = []
        var removes: @MainActor () -> Void = {}
        func all() -> String { reads.map { "\($0.what) \($0.read())" }.joined(separator: ", ") }
    }

    private struct Kinds: View {
        let kept: Kept
        @Bindable var model: UndoTests.Model
        let property: Binding<[UndoTests.Thing]>
        @State private var own = "甲乙"

        var body: some View {
            let _ = print("UNDOTRIAL BINDING while drawn: own now \(own), property \(property.wrappedValue.count), \(kept.all())")
            Text(model.names + own)
                .onAppear {
                    let state = $own, things = $model.things
                    kept.reads = [
                        ("state in braces", { state.wrappedValue }),
                        ("model in braces", { things.wrappedValue.map(\.id).joined() }),
                    ]
                    kept.removes = {
                        state.wrappedValue = "甲"
                        things.wrappedValue.removeLast()
                    }
                }
                .onChange(of: own) { print("UNDOTRIAL BINDING in an action: own now \(own), \(kept.all())") }
        }
    }

    func testTrialBindings() throws {
        let model = UndoTests.Model("甲乙"), kept = Kept()
        let shown = try Shown(Kinds(kept: kept, model: model, property: Bindable(model).things))
        defer { shown.close() }
        kept.removes()
        Shown.wait(0.5)
        print("UNDOTRIAL BINDING outside: \(kept.all())")
    }
}
