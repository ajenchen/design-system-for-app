import UIKit

/// Trial: writes down what iOS and our rows do while a row is moved, and says which parts of ours are left out.
public enum DragTrial {
    nonisolated(unsafe) public static var without: Set<String> = []
    /// Since the last `begin`.
    nonisolated(unsafe) public static var notes: [String] = []
    nonisolated(unsafe) public static var isMoving = false
    nonisolated(unsafe) private static var isListening = false
    nonisolated(unsafe) private static var start = 0.0

    /// Beside the folder in which the recorder wants its files.
    public static let file = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"]
        .map { URL(fileURLWithPath: $0).deletingLastPathComponent().appending(path: "drag.txt") }

    public static func note(_ line: String) {
        let time = String(format: "%.3f", ProcessInfo.processInfo.systemUptime - start)
        let line = "  \(time) \(line)"
        notes.append(line)
        guard let file else { return }
        let data = Data((line + "\n").utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            try? data.write(to: file)
        }
    }

    /// Where the cells stand now, from the top: where each begins, and how high it is.
    @MainActor
    public static func cells(_ list: UICollectionView) -> String {
        list.visibleCells.sorted { $0.frame.minY < $1.frame.minY }
            .map { "\(Int($0.frame.minY))+\(Int($0.frame.height))" }.joined(separator: " ")
    }

    private typealias Path = @convention(c) (UICollectionView, Selector, NSIndexPath) -> Bool
    private typealias Point = @convention(c) (UICollectionView, Selector, CGPoint) -> Void
    private typealias Plain = @convention(c) (UICollectionView, Selector) -> Void
    private typealias Batch = @convention(c) (
        UICollectionView, Selector, UnsafeRawPointer?, UnsafeRawPointer?, UnsafeRawPointer?, Bool, UnsafeRawPointer?, UnsafeRawPointer?
    ) -> UnsafeRawPointer?

    @MainActor
    public static func listen() {
        guard !isListening else { return }
        isListening = true
        NSSetUncaughtExceptionHandler { exception in
            DragTrial.note("STOPPED \(exception.name.rawValue): \(exception.reason ?? "")")
        }
        listenToBegin()
        listenToPoint()
        for name in ["endInteractiveMovement", "cancelInteractiveMovement", "reloadData"] { listenTo(name) }
        listenToBatches()
    }

    private static func find(_ name: String) -> (Method, Selector)? {
        let selector = NSSelectorFromString(name)
        guard let method = class_getInstanceMethod(UICollectionView.self, selector) else {
            note("iOS has no \(name)")
            return nil
        }
        return (method, selector)
    }

    @MainActor
    private static func listenToBegin() {
        guard let (method, selector) = find("beginInteractiveMovementForItemAtIndexPath:") else { return }
        let before = unsafeBitCast(method_getImplementation(method), to: Path.self)
        let now: @convention(block) (UICollectionView, NSIndexPath) -> Bool = { list, path in
            (notes, start, isMoving) = ([], ProcessInfo.processInfo.systemUptime, true)
            let isTaken = before(list, selector, path)
            note("begin \(path.item), taken \(isTaken): \(cells(list))")
            return isTaken
        }
        method_setImplementation(method, imp_implementationWithBlock(now))
    }

    @MainActor
    private static func listenToPoint() {
        guard let (method, selector) = find("updateInteractiveMovementTargetPosition:") else { return }
        let before = unsafeBitCast(method_getImplementation(method), to: Point.self)
        let now: @convention(block) (UICollectionView, CGPoint) -> Void = { list, point in
            note("to \(Int(point.y)): \(cells(list))")
            before(list, selector, point)
        }
        method_setImplementation(method, imp_implementationWithBlock(now))
    }

    @MainActor
    private static func listenTo(_ name: String) {
        guard let (method, selector) = find(name) else { return }
        let before = unsafeBitCast(method_getImplementation(method), to: Plain.self)
        let now: @convention(block) (UICollectionView) -> Void = { list in
            note("\(name): \(cells(list))")
            before(list, selector)
            guard name != "reloadData" else { return }
            note("\(name) is over: \(cells(list))")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { isMoving = false }
        }
        method_setImplementation(method, imp_implementationWithBlock(now))
    }

    /// All ways to change a list end here. Those of the finger are `tentative`.
    @MainActor
    private static func listenToBatches() {
        let name = "_performBatchUpdates:completion:invalidationContext:tentativelyForReordering:animator:animationHandler:"
        guard let (method, selector) = find(name) else { return }
        let before = unsafeBitCast(method_getImplementation(method), to: Batch.self)
        typealias Now = @convention(block) (
            UICollectionView, UnsafeRawPointer?, UnsafeRawPointer?, UnsafeRawPointer?, Bool, UnsafeRawPointer?, UnsafeRawPointer?
        ) -> UnsafeRawPointer?
        let now: Now = { list, updates, completion, context, isTentative, animator, handler in
            if isMoving {
                var who = ""
                if !isTentative {
                    for line in Thread.callStackSymbols.dropFirst(2).prefix(14) {
                        let words = line.split(separator: " ").dropFirst(3)
                        who += " < " + String(words.joined(separator: " ").prefix(90))
                    }
                }
                note("change, by the finger \(isTentative)\(who)")
            }
            return before(list, selector, updates, completion, context, isTentative, animator, handler)
        }
        method_setImplementation(method, imp_implementationWithBlock(now))
    }
}
