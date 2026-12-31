import SwiftUI

// While Storybook's pictures are taken, views report what they are, where they are and which tokens they use. All of it
// is compiled into debug builds only. In a release build every function here is the view itself.

public extension View {
    /// Names this view in the recording. Put it outside the padding and the background.
    #if !DEBUG
    @inlinable
    #endif
    @ViewBuilder
    func spec(
        _ name: String,
        label: String = "",
        tokens: @autoclosure () -> [SpecToken] = [],
        usage: @autoclosure () -> String? = nil
    ) -> some View {
        #if DEBUG
        if SpecRecorder.isRecording {
            modifier(SpecNodeModifier(name: name, label: label, tokens: tokens(), usage: usage()))
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Marks the content inside the padding of the nearest `spec`. The padding is measured from it, not declared.
    #if !DEBUG
    @inlinable
    #endif
    @ViewBuilder
    func specContent() -> some View {
        #if DEBUG
        if SpecRecorder.isRecording {
            modifier(SpecContentModifier())
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Marks the content of a sheet or a cover. In the recording it hides the screen behind it.
    #if !DEBUG
    @inlinable
    #endif
    @ViewBuilder
    func specSurface() -> some View {
        #if DEBUG
        if SpecRecorder.isRecording {
            modifier(SpecSurfaceModifier())
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if DEBUG
/// Writes the real frames and tokens of the views on screen to a file, for the UI test that takes the picture. It only
/// works when the test starts the app with the variable below.
enum SpecRecorder {
    static let output: URL? = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"].map(URL.init(fileURLWithPath:))

    static var isRecording: Bool { output != nil }

    /// Forgets the last screen. The recording carries `turn` from now on, so that the test knows which screen it reads.
    @MainActor
    static func begin(turn: Int) {
        SpecStore.shared.begin(turn: turn)
    }
}

private struct SpecScope: Equatable {
    var owner: UUID?
    var level = 0
}

private extension EnvironmentValues {
    @Entry var specScope = SpecScope()
}

private struct SpecNodeModifier: ViewModifier {
    let name: String
    let label: String
    let tokens: [SpecToken]
    let usage: String?

    @State private var id = UUID()
    @Environment(\.self) private var environment
    @Environment(\.specScope) private var scope

    func body(content: Content) -> some View {
        let id = id
        let facts = SpecFacts(
            name: name,
            label: label,
            usage: usage,
            tokens: tokens.map { $0.resolved(in: environment) },
            parent: scope.owner,
            level: scope.level
        )
        content
            .environment(\.specScope, SpecScope(owner: id, level: scope.level))
            .onGeometryChange(for: SpecGeometry.self) { proxy in
                SpecGeometry(frame: proxy.frame(in: .global), size: proxy.size)
            } action: { geometry in
                SpecStore.shared.update(id) { $0.geometry = geometry }
            }
            .onChange(of: facts, initial: true) { _, facts in
                SpecStore.shared.update(id) { $0.facts = facts }
            }
            .onAppear { SpecStore.shared.update(id) { $0.isVisible = true } }
            .onDisappear { SpecStore.shared.update(id) { $0.isVisible = false } }
    }
}

private struct SpecContentModifier: ViewModifier {
    @Environment(\.specScope) private var scope

    func body(content: Content) -> some View {
        let owner = scope.owner
        content.onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            guard let owner else { return }
            SpecStore.shared.update(owner) { $0.content = frame }
        }
    }
}

private struct SpecSurfaceModifier: ViewModifier {
    @Environment(\.specScope) private var scope

    func body(content: Content) -> some View {
        content
            .modifier(SpecNodeModifier(name: "Sheet", label: "", tokens: [], usage: ".sheet { … }"))
            .environment(\.specScope, SpecScope(owner: nil, level: scope.level + 1))
    }
}

/// iOS draws a sheet of partial height a little smaller. `size` is what the code asked for, `frame` what is on the screen.
private struct SpecGeometry: Equatable {
    var frame: CGRect
    var size: CGSize
}

struct SpecFacts: Equatable, Encodable {
    var name: String
    var label: String
    var usage: String?
    var tokens: [ResolvedToken]
    var parent: UUID?
    var level: Int
}

@MainActor
final class SpecStore {
    fileprivate struct Entry {
        var facts: SpecFacts?
        var geometry: SpecGeometry?
        var content: CGRect?
        var isVisible = false
        /// Later views are drawn above earlier ones.
        var order: Int
    }

    private struct Node: Encodable {
        var id: UUID
        var order: Int
        var frame: [Double]
        var size: [Double]
        var content: [Double]?
        var facts: SpecFacts
    }

    private struct Recording: Encodable {
        var turn: Int
        var nodes: [Node]
        var rows: [SpecRowNode]
    }

    static let shared = SpecStore()

    private var turn = 0
    private var entries: [UUID: Entry] = [:]
    private var rows: [UUID: SpecRowEntry] = [:]
    private var order = 0
    private var pending: Task<Void, Never>?

    func begin(turn: Int) {
        self.turn = turn
        entries = [:]
        rows = [:]
        scheduleWrite()
    }

    func updateRow(_ id: UUID, _ change: (inout SpecRowEntry) -> Void) {
        change(&rows[id, default: SpecRowEntry()])
        scheduleWrite()
    }

    fileprivate func update(_ id: UUID, _ change: (inout Entry) -> Void) {
        var entry = entries[id] ?? Entry(order: order)
        order += 1
        change(&entry)
        entries[id] = entry
        scheduleWrite()
    }

    private func scheduleWrite() {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .milliseconds(60))
            if !Task.isCancelled { write() }
        }
    }

    private func write() {
        guard let output = SpecRecorder.output else { return }
        let nodes = entries.compactMap { id, entry -> Node? in
            guard entry.isVisible, let facts = entry.facts, let geometry = entry.geometry else { return nil }
            return Node(
                id: id,
                order: entry.order,
                frame: Self.list(geometry.frame),
                size: Self.list(geometry.size.width, geometry.size.height),
                content: entry.content.map { Self.list($0) },
                facts: facts
            )
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        do {
            let recording = Recording(turn: turn, nodes: nodes, rows: rows.compactMap { $1.node(id: $0) })
            try encoder.encode(recording).write(to: output, options: .atomic)
        } catch {
            assertionFailure("The recording could not be written: \(error)")
        }
    }

    nonisolated static func list(_ frame: CGRect) -> [Double] { list(frame.minX, frame.minY, frame.width, frame.height) }

    private nonisolated static func list(_ numbers: CGFloat...) -> [Double] {
        numbers.map { (Double($0) * 1000).rounded() / 1000 }
    }
}
#endif
