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
        var chosen: Set<String> = []
        var text = ""
        var hasSheet = false
        var hasFullScreen = false
        var path: [String] = []
        var isWide = false
        @ObservationIgnored var list: ScrollViewProxy?
        var names: String { things.map(\.id).joined() }

        init(_ names: String) { things = UndoTests.list(names) }

        func remove(_ id: String) { undos.run("移除\(id)") { Bindable(self).things.remove([id]) } }

        func mark(_ names: String) {
            undos.run("標示") { Bindable(self).things.set(\.note, to: "好了", of: names.map { String($0) }) }
        }

        func write(_ note: String, on id: String) {
            func place() -> Int? { things.firstIndex { $0.id == id } }
            undos.run("備註", isPossible: { place() != nil }) {
                guard let index = place() else { return nil }
                let before = self.things[index].note
                self.things[index].note = note
                return { if let index = place() { self.things[index].note = before } }
            }
        }

        func markFirst() -> TakingBack? { Bindable(self).things.set(\.note, to: "好了", of: ["第1列"]) }

        func writeOnTop() -> (@MainActor () -> Void)? {
            things[0].note = "寫過的"
            return { self.things[0].note = "" }
        }

        func markChosen() {
            let marked = chosen
            undos.run("標示") { Bindable(self).things.set(\.note, to: "好了", of: marked) }
            chosen = []
        }
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            NavigationStack {
                ScrollViewReader { list in
                    List(model.things) { Text($0.id) }
                        .navigationTitle("喜好項目")
                        .undoButton($model.undos)
                        .onAppear { model.list = list }
                }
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
        XCTAssertEqual(model.undos.nextAgain?.name, "移除乙", "Nothing was removed, so the other one can still be done again")
        model.remove("甲")
        XCTAssertNil(model.undos.nextAgain, "Something else was done")
    }

    /// Somebody marks things and then deletes them for good. What is left of a step is taken back, and a step of which
    /// nothing is left is passed over, in both directions.
    func testNothingIsTakenBackThatIsGone() {
        let model = Model("甲乙丙丁")
        func note(_ id: String) -> String? { model.things.first { $0.id == id }?.note }
        model.remove("丁")
        model.mark("乙丙")
        model.things.removeAll { $0.id == "乙" }
        XCTAssertEqual(model.undos.next?.name, "標示", "丙 is still marked")
        model.undos.takeBackLast()
        XCTAssertEqual(note("丙"), "")
        XCTAssertEqual(model.names, "甲丙", "What is gone for good came back")
        model.undos.doAgain()
        XCTAssertEqual(note("丙"), "好了")

        model.things.removeAll { $0.id == "丙" }
        XCTAssertEqual(model.undos.next?.name, "移除丁", "Nothing that was marked is left")
        model.undos.takeBackLast()
        XCTAssertEqual(model.names, "甲丁")
        XCTAssertNil(model.undos.next)

        model.things.removeAll { $0.id == "丁" }
        XCTAssertNil(model.undos.nextAgain, "It is gone, so it cannot be removed again")
        model.undos.doAgain()
        XCTAssertEqual(model.names, "甲")
    }

    /// A step that says itself how it is taken back also says whether that is still possible. The others stay.
    func testOnlyTheStepOfWhatIsGoneIsPassedOver() {
        let model = Model("甲乙丙")
        model.remove("丙")
        model.write("寫過的", on: "乙")
        XCTAssertEqual(model.undos.next?.name, "備註")
        model.undos.takeBackLast()
        XCTAssertEqual(model.undos.nextAgain?.name, "備註")
        model.undos.doAgain()
        XCTAssertEqual(model.things.map(\.note), ["", "寫過的"])

        model.things.removeAll { $0.id == "乙" }
        XCTAssertEqual(model.undos.next?.name, "移除丙", "What it was written on is gone, and the other step is not")
        model.undos.takeBackLast()
        XCTAssertEqual(model.names, "甲丙")
    }

    /// Nothing is chosen any more once it is marked, or something else is. Done again, it marks the rows of then.
    func testDoingAgainMarksTheSameRows() {
        let model = Model("甲乙丙")
        model.chosen = ["甲", "乙"]
        model.markChosen()
        XCTAssertEqual(model.chosen, [])
        model.undos.takeBackLast()
        for chosen in [[], ["丙"]] as [Set<String>] {
            model.chosen = chosen
            model.undos.doAgain()
            XCTAssertEqual(model.things.map(\.note), ["好了", "好了", ""], "With \(chosen) chosen")
            model.undos.takeBackLast()
            XCTAssertEqual(model.things.map(\.note), ["", "", ""], "With \(chosen) chosen")
        }
    }

    /// What was changed again after a step is no longer about that step.
    func testWhatWasChangedAgainStays() {
        let model = Model("甲乙")
        model.mark("甲乙")
        model.things[0].note = "後來寫的"
        model.undos.takeBackLast()
        XCTAssertEqual(model.things.map(\.note), ["後來寫的", ""])
        model.mark("甲")
        model.mark("甲")
        model.undos.takeBackLast()
        XCTAssertEqual(model.things[0].note, "後來寫的", "The second time nothing changed, so it is no step")
    }

    /// The page that a step was done on may be closed, and the page before it still shows the step.
    func testStaysUntilTheLastPageIsClosed() {
        let model = Model("甲乙")
        model.undos.pages = 2
        model.remove("甲")
        model.remove("乙")
        model.undos.takeBackLast()
        model.undos.pages -= 1
        XCTAssertEqual([model.undos.next?.name, model.undos.nextAgain?.name], ["移除甲", "移除乙"])
        model.undos.pages -= 1
        XCTAssertEqual([model.undos.next?.name, model.undos.nextAgain?.name], [nil, nil])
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
            ("another one is marked", { model.mark("丙") }, "甲丙", "標示", ""),
            ("it is deleted for good", { model.things.removeLast() }, "甲", "移除丁", ""),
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

    private struct Reading: View {
        let model: Model
        /// As a step has it in its braces: a binding that was made before something was removed. One that the page itself
        /// keeps, iOS brings up to date each time it draws the page.
        let things: @MainActor () -> [Thing]
        let tell: (_ inAction: Bool, [Thing]) -> Void

        var body: some View {
            let _ = tell(false, things())
            Text(model.names).onChange(of: model.names) { tell(true, things()) }
        }
    }

    /// Only iOS, nothing of ours: why the button asks in an action whether the things of a step are still there.
    func testBindingWhileAPageIsDrawn() throws {
        let model = Model("甲乙"), made = Bindable(model).things
        var drawn: [String] = [], inAction: [String] = []
        let shown = try Shown(Reading(model: model, things: { made.wrappedValue }) { isAction, things in
            if isAction { inAction.append(things.map(\.id).joined()) } else { drawn.append(things.map(\.id).joined()) }
        })
        defer { shown.close() }
        XCTAssertTrue(Shown.waits { !drawn.isEmpty }, "The page is not drawn")
        drawn = []
        model.things.removeLast()
        XCTAssertTrue(Shown.waits { !inAction.isEmpty }, "The page is not drawn again")
        XCTAssertEqual(drawn.last, "甲乙", "While the page is drawn: as it was when the binding was made")
        XCTAssertEqual(inAction, ["甲"], "In an action: as it is")
    }

    /// What was marked at the top of a long list is taken back, and done again, while somebody reads its end.
    func testRowThatCameBackIsSeen() throws {
        let model = Model("")
        model.things = (1...60).map { Thing(id: "第\($0)列") }
        let shown = try Shown(Page(model: model))
        defer { shown.close() }
        let rows = try XCTUnwrap(shown.all(UICollectionView.self).first)
        func isAtTheTop() -> Bool { rows.contentOffset.y < 100 }
        let steps: [() -> Void] = [
            { model.undos.run("移除") { Bindable(model).things.remove(["第1列"])?.showing { model.list?.scrollTo("第1列") } } },
            { model.undos.takeBackLast() },
            { model.undos.run("標示") { model.markFirst()?.showing { model.list?.scrollTo("第1列") } } },
            { model.undos.takeBackLast() },
            { model.undos.doAgain() },
            { model.undos.run("備註", showing: { model.list?.scrollTo("第1列") }) { model.writeOnTop() } },
            { model.undos.takeBackLast() },
            { model.undos.doAgain() },
        ]
        for (index, step) in steps.enumerated() {
            model.list?.scrollTo("第60列")
            XCTAssertTrue(Shown.waits { !isAtTheTop() }, "The list does not scroll, so this proves nothing")
            step()
            // What is done at first is done to a row that somebody sees.
            let isShown = ![0, 2, 5].contains(index)
            _ = Shown.waits(2) { isAtTheTop() == isShown }
            Shown.wait(0.3)
            XCTAssertEqual(isAtTheTop(), isShown, "After step \(index)")
        }
    }

    private struct Covered: View {
        @Bindable var model: Model

        var body: some View {
            VStack {
                TextField("備註", text: $model.text, axis: .vertical)
                Page(model: model)
            }
            .sheet(isPresented: $model.hasSheet) { Text("上面的頁") }
            .fullScreenCover(isPresented: $model.hasFullScreen) { Text("上面的頁") }
        }
    }

    /// Where iOS takes back what was written in its own field below another page, this page takes back what was done too.
    func testTakesBackBelowAnotherPageAsIOSDoes() throws {
        for cover in [\Model.hasFullScreen, \.hasSheet] {
            let iOS = try isTakenBack(below: cover, ours: false), ours = try isTakenBack(below: cover, ours: true)
            print("COVERED \(cover): iOS takes back \(iOS), ours \(ours)")
            // ⌘Z did it on an iPhone and an iPad, so without this the way to ask is wrong.
            if cover == \.hasFullScreen { XCTAssertTrue(iOS, "iOS takes nothing back below a page that fills the screen") }
            XCTAssertEqual(ours, iOS, "\(cover)")
        }
    }

    /// ⌘Z goes to the undo manager that the first responder finds, and to that of the page on top where there is none.
    private func isTakenBack(below cover: ReferenceWritableKeyPath<Model, Bool>, ours: Bool) throws -> Bool {
        let model = Model("甲乙"), shown = try Shown(Covered(model: model))
        defer { shown.close() }
        func asked() -> UndoManager? {
            let first: UIResponder? = shown.all(UIView.self).first(where: \.isFirstResponder)
            let top: UIResponder? = shown.window.rootViewController?.presentedViewController
            return (first ?? top ?? shown.window).undoManager
        }
        if ours {
            model.remove("乙")
        } else {
            let field = try XCTUnwrap(shown.all(UITextView.self).first)
            XCTAssertTrue(field.becomeFirstResponder(), "Nobody can write")
            field.insertText("字")
            XCTAssertTrue(Shown.waits { model.text == "字" }, "Nothing was written")
        }
        XCTAssertTrue(Shown.waits { asked()?.canUndo == true }, "iOS would not take it back without the other page either")
        model[keyPath: cover] = true
        XCTAssertTrue(Shown.waits { shown.window.rootViewController?.presentedViewController != nil }, "Nothing lies above")
        Shown.wait(1)
        asked()?.undo()
        return Shown.waits(2) { ours ? model.names == "甲乙" : model.text.isEmpty }
    }

    /// iOS gives the keyboard back to a field when the page above it closes. Whether it still does where something can be
    /// taken back: then this page would like to be the first responder too, for the shake.
    func testFieldWritesOnAfterAnotherPage() throws {
        for cover in [\Model.hasFullScreen, \.hasSheet] {
            let iOS = try writesOn(after: cover, hasUndo: false), ours = try writesOn(after: cover, hasUndo: true)
            print("WRITES ON \(cover): iOS \(iOS), with something to take back \(ours)")
            XCTAssertEqual(ours, iOS, "\(cover)")
        }
    }

    private func writesOn(after cover: ReferenceWritableKeyPath<Model, Bool>, hasUndo: Bool) throws -> Bool {
        let model = Model("甲乙"), shown = try Shown(Covered(model: model))
        defer { shown.close() }
        if hasUndo { model.remove("乙") }
        Shown.wait(0.5)
        let field = try XCTUnwrap(shown.all(UITextView.self).first)
        XCTAssertTrue(field.becomeFirstResponder(), "Nobody can write")
        field.insertText("字")
        Shown.wait(0.5)
        try openAndClose(cover, of: model, in: shown)
        return Shown.waits(2) { field.isFirstResponder }
    }

    private func openAndClose(
        _ cover: ReferenceWritableKeyPath<Model, Bool>, of model: Model, in shown: Shown, meanwhile: () -> Void = {}
    ) throws {
        let page = try XCTUnwrap(shown.window.rootViewController)
        model[keyPath: cover] = true
        XCTAssertTrue(Shown.waits { page.presentedViewController != nil }, "Nothing lies above")
        Shown.wait(1)
        meanwhile()
        Shown.wait(0.5)
        model[keyPath: cover] = false
        XCTAssertTrue(Shown.waits { page.presentedViewController == nil }, "It still lies above")
        Shown.wait(0.5)
    }

    /// What is done in a sheet is often for the page below it, where a shake takes it back once the sheet is closed.
    func testShakeFindsWhatWasDoneInASheet() throws {
        for cover in [\Model.hasFullScreen, \.hasSheet] {
            let model = Model("甲乙"), shown = try Shown(Covered(model: model))
            defer { shown.close() }
            try openAndClose(cover, of: model, in: shown) { model.remove("乙") }
            let listens = Shown.waits(2) { shown.all(ShakeListener.Responder.self).contains(where: \.isFirstResponder) }
            XCTAssertTrue(listens, "\(cover): nobody is asked after a shake")
        }
    }

    private struct Tabs: View {
        let isReadOutside: Bool
        @State private var things = UndoTests.list("甲乙丙")

        var body: some View {
            TabView {
                Tab("喜好項目", systemImage: "star") {
                    if isReadOutside {
                        let things = things
                        ScrollViewReader { _ in List(things) { Text($0.id) } }
                    } else {
                        ScrollViewReader { _ in List(things) { Text($0.id) } }
                    }
                }
            }
            .onAppear { things.removeAll { $0.id == "乙" } }
        }
    }

    /// When iOS sees it in there too, a page reads it where it likes: take the line out of Undo.spec.md and its example.
    func testListMissesWhatChangesAsTheTabsAppear() throws {
        for isReadOutside in [true, false] {
            let shown = try Shown(Tabs(isReadOutside: isReadOutside))
            Shown.wait(0.5)
            let rows = shown.all(UICollectionView.self).map { $0.numberOfItems(inSection: 0) }
            XCTAssertEqual(rows, [isReadOutside ? 2 : 3], "Read \(isReadOutside ? "outside" : "inside")")
            shown.close()
        }
    }

    private struct Opening: View {
        let isReadOutside: Bool
        @State private var things = UndoTests.list("甲乙丙")
        @State private var path = ["投影機"]

        var body: some View {
            if isReadOutside {
                let things = things
                NavigationStack(path: $path) {
                    Text("器材").navigationDestination(for: String.self) { _ in List(things) { Text($0.id) } }
                }
                .onAppear(perform: change)
            } else {
                NavigationStack(path: $path) {
                    Text("器材").navigationDestination(for: String.self) { _ in List(things) { Text($0.id) } }
                }
                .onAppear(perform: change)
            }
        }

        private func change() { things.removeAll { $0.id == "乙" } }
    }

    /// The same on a page that is open from the start, as `undo-detail`. When iOS sees it there too, take that out of
    /// Undo.spec.md.
    func testPageMissesWhatChangesAsItOpens() throws {
        for isReadOutside in [true, false] {
            let shown = try Shown(Opening(isReadOutside: isReadOutside))
            Shown.wait(0.5)
            let rows = shown.all(UICollectionView.self).map { $0.numberOfItems(inSection: 0) }
            XCTAssertEqual(rows, [isReadOutside ? 2 : 3], "Read \(isReadOutside ? "outside" : "inside")")
            shown.close()
        }
    }

    private final class Kept {}

    /// A page with something in `@State` that tells whether iOS still holds it.
    private struct Closing: View {
        enum Way: CaseIterable { case nothingDone, iOSAlone, ours }

        let way: Way
        let tell: (Kept) -> Void
        @State private var kept = Kept()
        @State private var things = UndoTests.list("甲乙")
        @State private var undos = Undos()
        @State private var actions: [() -> Void] = []
        /// Most pages have it, and then a step holds it too.
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            ScrollViewReader { list in
                List(things) { Text($0.id) }
                    .undoButton($undos)
                    .onAppear {
                        tell(kept)
                        switch way {
                        case .nothingDone: break
                        case .iOSAlone: actions = [{ things = [] }]
                        case .ours: undos.run("移除") { $things.remove(["乙"])?.showing { list.scrollTo("乙") } }
                        }
                    }
            }
        }
    }

    /// Where a page keeps in `@State` something to do that uses the page, iOS alone never lets go of it once it is closed. So
    /// a closed page with steps would stay as well, unless they are thrown away.
    func testClosedPageIsLetGo() throws {
        for way in Closing.Way.allCases {
            weak var kept: Kept?
            let model = Model("")
            model.path = ["頁"]
            let shown = try Shown(OpeningAgain(model: model) { Closing(way: way) { kept = $0 } })
            XCTAssertTrue(Shown.waits { kept != nil }, "The page does not open")
            XCTAssertTrue(
                Shown.waits { shown.window.undoManager?.canUndo == (way == .ours) }, "iOS does not know what was done: \(way)"
            )
            model.path = []
            XCTAssertEqual(Shown.waits(3) { kept == nil }, way != .iOSAlone, "Whether iOS has let go of the page: \(way)")
            shown.close()
        }
    }

    private struct OpeningAgain<Opened: View>: View {
        @Bindable var model: Model
        @ViewBuilder let opened: Opened

        var body: some View {
            NavigationStack(path: $model.path) {
                Text("前一頁").navigationDestination(for: String.self) { _ in opened }
            }
        }
    }

    private struct Beside: View {
        @Bindable var model: Model
        @Environment(\.horizontalSizeClass) private var width

        var body: some View {
            NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: .constant(.sidebar)) {
                List(model.things) { Text($0.id) }.undoButton($model.undos)
            } detail: {
                Text("選一列")
            }
            .onChange(of: width, initial: true) { model.isWide = width == .regular }
        }
    }

    /// The list goes to another place when an iPhone Duo is opened and folded, and what was done on it stays.
    func testStaysWhenThePhoneIsFolded() throws {
        let model = Model("甲乙"), shown = try Shown(Beside(model: model))
        defer { shown.close() }
        model.remove("乙")
        for isWide in [true, false, true, false] {
            shown.window.traitOverrides.horizontalSizeClass = isWide ? .regular : .compact
            XCTAssertTrue(Shown.waits { model.isWide == isWide }, "The page does not become \(isWide ? "wide" : "narrow")")
            Shown.wait(1)
            XCTAssertEqual(model.undos.next?.name, "移除乙", isWide ? "Opened" : "Folded")
        }
    }

    /// The button of a title bar that is no menu, in the same place.
    private struct Plain: View {
        let isGrey: Bool

        var body: some View {
            NavigationStack {
                List(UndoTests.list("甲乙")) { Text($0.id) }
                    .navigationTitle("喜好項目")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("還原", systemImage: "arrow.uturn.backward") {}.disabled(isGrey)
                        }
                        ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    }
            }
        }
    }

    /// Where the symbol stands in the title bar, and how dark it is.
    private struct Symbol: Equatable {
        let columns: ClosedRange<Int>
        let rows: ClosedRange<Int>
        let darkest: UInt8
    }

    /// The button also opens a menu, and that changes nothing about its looks.
    func testButtonLooksAsAnyOther() throws {
        let plain = try [false, true].map { isGrey in
            let shown = try Shown(Plain(isGrey: isGrey))
            defer { shown.close() }
            return try XCTUnwrap(symbol(in: shown), "There is no button")
        }
        XCTAssertLessThan(plain[0].darkest, plain[1].darkest, "A grey one looks the same, so this proves nothing")
        let model = Model("甲乙")
        model.remove("甲")
        let shown = try Shown(Page(model: model))
        defer { shown.close() }
        let states: [(what: String, act: () -> Void, looks: Symbol)] = [
            ("Something can be taken back", {}, plain[0]),
            ("It can only be done again", { model.undos.takeBackLast() }, plain[0]),
            ("Neither", { model.things.removeAll { $0.id == "甲" } }, plain[1]),
        ]
        for state in states {
            state.act()
            _ = Shown.waits(2) { (try? symbol(in: shown)) == state.looks }
            XCTAssertEqual(try symbol(in: shown), state.looks, state.what)
        }
    }

    /// `nil` as long as there is nothing in the bar.
    private func symbol(in shown: Shown) throws -> Symbol? {
        let bar = try XCTUnwrap(shown.all(UINavigationBar.self).first), all = bar.convert(bar.bounds, to: nil)
        // The end of the line that the buttons stand on.
        let place = CGRect(x: all.maxX - 90, y: all.minY, width: 90, height: 54).integral
        let width = Int(place.width), height = Int(place.height), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: place.size, format: format).image { _ in
            let window = shown.window
            window.drawHierarchy(in: window.bounds.offsetBy(dx: -place.minX, dy: -place.minY), afterScreenUpdates: true)
        }
        var grey = [UInt8](repeating: 255, count: width * height)
        let context = CGContext(
            data: &grey, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        )
        try XCTUnwrap(context).draw(
            try XCTUnwrap(picture.cgImage), in: CGRect(x: 0, y: 0, width: width, height: height)
        )
        let darkest = try XCTUnwrap(grey.min()), ground = try XCTUnwrap(grey.max())
        let inked = grey.indices.filter { Int(grey[$0]) * 2 < Int(darkest) + Int(ground) }
        let columns = inked.map { $0 % width }, rows = inked.map { $0 / width }
        guard let left = columns.min(), let right = columns.max(), let top = rows.min(), let bottom = rows.max() else { return nil }
        return Symbol(columns: left...right, rows: top...bottom, darkest: darkest)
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
