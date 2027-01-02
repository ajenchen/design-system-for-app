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
/// What is more than a removal from a list does it, and returns what takes it back:
///
///     undos.run("歸還") {
///         let before = loan
///         loan = nil
///         return { loan = before }
///     }
public struct Undos {
    struct Step {
        let id = UUID()
        let name: String
        let action: @MainActor () -> (@MainActor () -> Void)?
        var takeBack: @MainActor () -> Void
    }

    private(set) var done: [Step] = []
    private(set) var undone: [Step] = []

    var isEmpty: Bool { done.isEmpty && undone.isEmpty }

    public init() {}

    /// Does something that can be taken back, and done again after that.
    ///
    /// - Parameters:
    ///   - name: What is done, without 還原: 移除, 狀態, 3件. The button writes 還原 before it, and iOS writes 還原 or 重做
    ///     when it asks after a shake.
    ///   - action: Does it, now and each time it is done again. Returns what takes back this and nothing that was done
    ///     later, or `nil` where nothing has changed.
    @MainActor
    public mutating func run(
        _ name: LocalizedStringResource, action: @escaping @MainActor () -> (@MainActor () -> Void)?
    ) {
        run(String(localized: name), action: action)
    }

    @MainActor
    @_disfavoredOverload
    public mutating func run(_ name: String, action: @escaping @MainActor () -> (@MainActor () -> Void)?) {
        guard let takeBack = action() else { return }
        done.append(Step(name: name, action: action, takeBack: takeBack))
        // As in UndoManager: "as soon as a new undo operation is registered, any existing redo stack is cleared",
        // https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/UndoManager.html
        undone = []
    }

    @MainActor
    mutating func takeBackLast() {
        guard let step = done.popLast() else { return }
        step.takeBack()
        undone.append(step)
    }

    @MainActor
    mutating func doAgain() {
        guard var step = undone.popLast(), let takeBack = step.action() else { return }
        step.takeBack = takeBack
        done.append(step)
    }
}

public extension Binding {
    /// Takes something out of a list, for `Undos.run`.
    ///
    /// - Returns: What puts it back and changes nothing else, or `nil` where none of it is in the list.
    @MainActor
    func remove<Item: Identifiable>(_ ids: some Collection<Item.ID>) -> (@MainActor () -> Void)? where Value == [Item] {
        let before = wrappedValue, gone = Set(before.map(\.id)).intersection(ids)
        guard !gone.isEmpty else { return nil }
        withAnimation { wrappedValue.removeAll { gone.contains($0.id) } }
        return { withAnimation { wrappedValue.putBack(gone, from: before) } }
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
