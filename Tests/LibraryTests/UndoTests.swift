@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// What is taken back, and done again, by the button and by iOS.
@MainActor
final class UndoTests: XCTestCase {
    struct Thing: Identifiable, Equatable {
        let id: String
        var note = ""
    }

    @MainActor @Observable
    final class Model {
        var undos = Undos()
        var things: [Thing]
        var names: String { things.map(\.id).joined() }

        init(_ names: String) { things = UndoTests.list(names) }

        func remove(_ id: String) { undos.run("移除\(id)") { Bindable(self).things.remove([id]) } }
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            NavigationStack {
                List(model.things) { Text($0.id) }
                    .navigationTitle("喜好項目")
                    .undoButton($model.undos)
            }
        }
    }

    private static func list(_ names: String) -> [Thing] { names.map { Thing(id: String($0)) } }

    /// A removal that is taken back changes nothing that was added, sorted, written or taken out after it.
    func testOnlyWhatWasTakenOutComesBack() {
        let before = Self.list("甲乙丙丁")
        let cases = [
            ("nothing else", gone: "乙丙", now: "甲丁", after: "甲乙丙丁"),
            ("one more at the end", gone: "丁", now: "甲乙丙新", after: "甲乙丙丁新"),
            ("one more on top", gone: "丙", now: "新甲乙丁", after: "新甲乙丙丁"),
            ("one more above the first", gone: "甲", now: "新乙丙丁", after: "新甲乙丙丁"),
            ("sorted", gone: "乙", now: "丁甲丙", after: "丁甲乙丙"),
            ("another one taken out for good", gone: "甲", now: "乙丁", after: "甲乙丁"),
            ("all gone, and a new one", gone: "甲乙丙丁", now: "新", after: "甲乙丙丁新"),
            ("there again already", gone: "乙", now: "甲乙丙丁", after: "甲乙丙丁"),
        ]
        for (name, gone, now, after) in cases {
            var things = Self.list(now)
            things.putBack(Set(gone.map { String($0) }), from: before)
            XCTAssertEqual(things.map(\.id).joined(), after, name)
        }
        var things = [Thing(id: "甲", note: "寫過的"), Thing(id: "丙")]
        things.putBack(["乙"], from: Self.list("甲乙丙"))
        XCTAssertEqual(things, [Thing(id: "甲", note: "寫過的"), Thing(id: "乙"), Thing(id: "丙")], "What was written is gone")
    }

    /// Nothing that was changed in between is lost, neither when something is done again nor when that is taken back.
    func testDoingAgainChangesNothingElse() {
        let model = Model("甲乙丙丁")
        model.remove("乙")
        model.undos.takeBackLast()
        model.things = Self.list("新丁丙乙甲")
        model.things[1].note = "寫過的"
        model.undos.doAgain()
        XCTAssertEqual(model.names, "新丁丙甲", "Done again after the list was sorted")
        model.things.append(Thing(id: "後"))
        model.undos.takeBackLast()
        XCTAssertEqual(model.names, "新丁丙乙甲後", "Behind what it stood behind when it was done again")
        XCTAssertEqual(model.things[1].note, "寫過的")

        model.remove("無")
        XCTAssertEqual(model.undos.undone.count, 1, "Nothing was removed, so what was taken back can still be done again")
        model.things.removeAll { $0.id == "乙" }
        model.undos.doAgain()
        XCTAssertTrue(model.undos.isEmpty, "It is gone for good, so there is nothing to do again and nothing to take back")
    }

    /// ⌘Z, a shake and three fingers ask the undo manager of the window. It knows what the button would take back, and
    /// what can be done again, also where the button has taken it back.
    func testIOSTakesBackAndDoesAgain() throws {
        let model = Model("甲乙丙丁"), shown = try Shown(Page(model: model))
        defer { shown.close() }
        let iOS = try XCTUnwrap(shown.window.undoManager)
        let steps: [(what: String, act: () -> Void, names: String, back: String, again: String)] = [
            ("one removed", { model.remove("乙") }, "甲丙丁", "移除乙", ""),
            ("another one removed", { model.remove("丙") }, "甲丁", "移除丙", ""),
            ("iOS takes one back", { iOS.undo() }, "甲丙丁", "移除乙", "移除丙"),
            ("the button takes back the other one", { model.undos.takeBackLast() }, "甲乙丙丁", "", "移除乙"),
            ("iOS does it again", { iOS.redo() }, "甲丙丁", "移除乙", "移除丙"),
            ("iOS does the other one again", { iOS.redo() }, "甲丁", "移除丙", ""),
            ("iOS takes it back once more", { iOS.undo() }, "甲丙丁", "移除乙", "移除丙"),
            ("something else is removed", { model.remove("丁") }, "甲丙", "移除丁", ""),
            ("iOS has nothing to do again", { iOS.redo() }, "甲丙", "移除丁", ""),
        ]
        for step in steps {
            step.act()
            func now() -> [String] {
                [model.names, iOS.canUndo ? iOS.undoActionName : "", iOS.canRedo ? iOS.redoActionName : ""]
            }
            let expected = [step.names, step.back, step.again]
            _ = Shown.waits(2) { now() == expected }
            // What comes a moment too late counts too.
            Shown.wait(0.2)
            XCTAssertEqual(now(), expected, "\(step.what): the list, what iOS takes back, and what it does again")
        }
    }

    /// What is registered at the same moment iOS takes back at once. Both pages come at the same moment.
    func testOfTwoPagesOnlyOneIsTakenBack() throws {
        let pages = [Model("甲乙"), Model("甲乙")]
        pages.forEach { $0.remove("乙") }
        let shown = try Shown(HStack(spacing: 0) {
            Page(model: pages[0])
            Page(model: pages[1])
        })
        defer { shown.close() }
        let iOS = try XCTUnwrap(shown.window.undoManager)
        for count in 1...2 {
            XCTAssertTrue(Shown.waits { iOS.canUndo }, "iOS does not know what can be taken back")
            iOS.undo()
            Shown.wait(0.5)
            XCTAssertEqual(pages.filter { $0.names == "甲乙" }.count, count, "How many pages have theirs back")
        }
    }
}
