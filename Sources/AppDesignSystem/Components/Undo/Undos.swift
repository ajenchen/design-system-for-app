import Observation
import SwiftUI

/// What was done on a page and can be taken back, and what was taken back and can be done again. Rules: Undo.spec.md.
///
///     @State private var undos = Undos()
///
///     List { … }
///         .searchable(text: $text)
///         .undoButton($undos)
///
///     undos.run("移除") { $items.remove([item.id]) }
///
///     let marked = chosen
///     undos.run("標示") { $items.set(\.status, to: .done, of: marked) }
///
/// What is in the braces runs once more when it is done again, and by then nothing may be chosen any more.
///
/// Anything else is done in the braces, which return what takes it back:
///
///     undos.run("歸還") {
///         let before = loan
///         loan = nil
///         return { loan = before }
///     }
///
/// Where the thing that it is about can go, `isPossible:` says whether it is still there. Where it may be out of sight,
/// `showing:` scrolls there.
@MainActor
@Observable
public final class Undos {
    struct Step {
        let id = UUID()
        let name: String
        let action: @MainActor () -> TakingBack?
        var back: TakingBack
    }

    /// What a page keeps of a step. The step itself holds the page, and iOS would let go of neither.
    struct Told: Equatable {
        let id: UUID
        let name: String

        init(_ step: Step) { (id, name) = (step.id, step.name) }
    }

    private var done: [Step] = []
    private var undone: [Step] = []
    /// How many pages show the button. A step holds what its braces use: the page with its `@State`, and so this. Unless
    /// the last page leaves nothing here, iOS never lets go of any of it.
    @ObservationIgnored var pages = 0 {
        didSet { if pages == 0 { (done, undone) = ([], []) } }
    }

    nonisolated public init() {}

    /// Does something that can be taken back, and done again after that.
    ///
    /// - Parameters:
    ///   - name: What is done, without 還原: 移除, 狀態, 3件. The button writes 還原 before it, and iOS writes 還原 or 重做
    ///     when it asks after a shake.
    ///   - isPossible: Whether what it is about is still there. Otherwise this is passed over, and nothing else.
    ///   - result: Scrolls to what has changed, each time it was taken back or done again: `TakingBack.showing`.
    ///   - action: Does it, now and each time it is done again. Returns what takes back this and nothing that was done
    ///     later, or `nil` where nothing has changed.
    public func run(
        _ name: LocalizedStringResource, isPossible: @escaping @MainActor () -> Bool = { true },
        showing result: @escaping @MainActor () -> Void = {},
        action: @escaping @MainActor () -> (@MainActor () -> Void)?
    ) {
        run(String(localized: name), isPossible: isPossible, showing: result, action: action)
    }

    @_disfavoredOverload
    public func run(
        _ name: String, isPossible: @escaping @MainActor () -> Bool = { true },
        showing result: @escaping @MainActor () -> Void = {},
        action: @escaping @MainActor () -> (@MainActor () -> Void)?
    ) {
        run(name) {
            action().map { TakingBack(act: $0, isPossible: isPossible, isPossibleAgain: isPossible).showing(result) }
        }
    }

    /// For what a list does itself: `$items.remove(…)`, `$items.set(…)`.
    public func run(_ name: LocalizedStringResource, action: @escaping @MainActor () -> TakingBack?) {
        run(String(localized: name), action: action)
    }

    @_disfavoredOverload
    public func run(_ name: String, action: @escaping @MainActor () -> TakingBack?) {
        guard let back = action() else { return }
        done.append(Step(name: name, action: action, back: back))
        // As in UndoManager: "as soon as a new undo operation is registered, any existing redo stack is cleared",
        // https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/UndoManager.html
        undone = []
    }

    /// Another value whenever something is done, taken back or done again.
    var steps: [[UUID]] { [done, undone].map { $0.map(\.id) } }

    /// What is taken back next. Something that is gone for good in the meantime has nothing left to take back. Not while a
    /// page is drawn: see `UndoOfPage.ask`.
    var next: Step? { done.last { $0.back.isPossible() } }
    var nextAgain: Step? { undone.last { $0.back.isPossibleAgain() } }

    func takeBackLast() {
        guard let index = done.lastIndex(where: { $0.back.isPossible() }) else { return }
        let step = done[index]
        done.removeSubrange(index...)
        step.back.act()
        step.back.show()
        undone.append(step)
    }

    func doAgain() {
        guard let index = undone.lastIndex(where: { $0.back.isPossibleAgain() }) else { return }
        var step = undone[index]
        undone.removeSubrange(index...)
        guard let back = step.action() else { return }
        back.show()
        step.back = back
        done.append(step)
    }
}

/// What takes back a change of a list, and whether what was changed is still there.
public struct TakingBack {
    let act: @MainActor () -> Void
    var isPossible: @MainActor () -> Bool = { true }
    var isPossibleAgain: @MainActor () -> Bool = { true }
    fileprivate(set) var show: @MainActor () -> Void = {}

    /// Runs each time it was taken back or done again, and not when it is done at first: “you might scroll the document to
    /// show the restored paragraph”, https://developer.apple.com/design/human-interface-guidelines/undo-and-redo
    ///
    ///     undos.run("移除") { $items.remove([id])?.showing { list.scrollTo(id) } }
    public func showing(_ result: @escaping @MainActor () -> Void) -> TakingBack {
        var one = self
        // The list has to know the row first.
        one.show = { Task { withAnimation { result() } } }
        return one
    }
}

@MainActor
public extension Binding {
    /// Takes something out of a list, for `Undos.run`. Taken back, it comes back and nothing else changes.
    func remove<Item: Identifiable>(_ ids: some Collection<Item.ID>) -> TakingBack? where Value == [Item] {
        let before = wrappedValue, gone = Set(before.map(\.id)).intersection(ids)
        guard !gone.isEmpty else { return nil }
        withAnimation { wrappedValue.removeAll { gone.contains($0.id) } }
        return TakingBack {
            withAnimation { wrappedValue.putBack(gone, from: before) }
        } isPossible: {
            !gone.isSubset(of: wrappedValue.map(\.id))
        } isPossibleAgain: {
            wrappedValue.contains { gone.contains($0.id) }
        }
    }

    /// Changes the same of several things in a list, for `Undos.run`. Taken back, each one that is still there and was not
    /// changed again is as it was.
    func set<Item: Identifiable, Part: Equatable>(
        _ part: WritableKeyPath<Item, Part>, to new: Part, of ids: some Collection<Item.ID>
    ) -> TakingBack? where Value == [Item] {
        let changed = wrappedValue.filter { ids.contains($0.id) && $0[keyPath: part] != new }
        let before = Dictionary(changed.map { ($0.id, $0[keyPath: part]) }) { first, _ in first }
        guard !before.isEmpty else { return nil }
        func change(where now: (Part) -> Bool, to value: (Part) -> Part) {
            var items = wrappedValue
            for index in items.indices where now(items[index][keyPath: part]) {
                if let old = before[items[index].id] { items[index][keyPath: part] = value(old) }
            }
            withAnimation { wrappedValue = items }
        }
        change { _ in true } to: { _ in new }
        return TakingBack {
            change { $0 == new } to: { $0 }
        } isPossible: {
            wrappedValue.contains { before[$0.id] != nil && $0[keyPath: part] == new }
        } isPossibleAgain: {
            wrappedValue.contains { before[$0.id] != nil && $0[keyPath: part] != new }
        }
    }
}

extension Array where Element: Identifiable {
    /// `self = before` would also throw away what was added since then, and how the list was sorted. The example of Apple
    /// adds only the one element again too:
    /// https://developer.apple.com/documentation/foundation/undomanager/registerundo(withtarget:handler:)
    ///
    /// Each one comes behind what it stood behind. Where none of that is left, it comes before the others that were there.
    mutating func putBack(_ ids: Set<Element.ID>, from before: [Element]) {
        func place(of one: Element) -> Int? { firstIndex { $0.id == one.id } }
        for (index, one) in before.enumerated() where ids.contains(one.id) && place(of: one) == nil {
            let above = before[..<index].last { place(of: $0) != nil }.flatMap(place)
            let others = firstIndex { now in before.contains { $0.id == now.id } }
            insert(one, at: above.map { $0 + 1 } ?? others ?? 0)
        }
    }
}
