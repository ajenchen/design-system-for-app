import SwiftUI

// How the rows of a list stand, for the check `npm run ios:rows`. Storybook does not read it. Like everything here it is
// compiled into debug builds only.

public extension View {
    /// Says how this row stands, and why. `line` is where the first line of its text is.
    #if !DEBUG
    @inlinable
    #endif
    @ViewBuilder
    func specRow(placement: String, reason: String?, line: VerticalAlignment) -> some View {
        #if DEBUG
        if SpecRecorder.isRecording, !DragTrial.without.contains("spec") {
            modifier(SpecRowModifier(facts: SpecRowFacts(placement: placement, reason: reason), line: line))
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Says what this is in the nearest `specRow`.
    #if !DEBUG
    @inlinable
    #endif
    @ViewBuilder
    func specRowPart(_ kind: String) -> some View {
        #if DEBUG
        if SpecRecorder.isRecording, !DragTrial.without.contains("spec") {
            modifier(SpecRowPartModifier(kind: kind))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if DEBUG
struct SpecRowFacts: Equatable {
    var placement: String
    var reason: String?
}

private extension EnvironmentValues {
    @Entry var specRow: UUID?
}

private struct SpecRowModifier: ViewModifier {
    let facts: SpecRowFacts
    let line: VerticalAlignment

    @State private var id = UUID()
    @Environment(\.specRow) private var outer

    func body(content: Content) -> some View {
        let (id, outer) = (id, outer)
        content
            .environment(\.specRow, id)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                SpecStore.shared.updateRow(id) { $0.frame = frame }
            }
            .overlay(alignment: Alignment(horizontal: .leading, vertical: line)) {
                Color.clear
                    .frame(width: 1, height: 0)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { y in
                        SpecStore.shared.updateRow(id) { $0.line = y }
                    }
            }
            .onChange(of: facts, initial: true) { _, facts in
                SpecStore.shared.updateRow(id) { ($0.facts, $0.outer) = (facts, outer) }
            }
            .onAppear { SpecStore.shared.updateRow(id) { $0.isVisible = true } }
            .onDisappear { SpecStore.shared.updateRow(id) { $0.isVisible = false } }
    }
}

private struct SpecRowPartModifier: ViewModifier {
    let kind: String

    @State private var id = UUID()
    @Environment(\.specRow) private var row

    func body(content: Content) -> some View {
        let (id, kind) = (id, kind)
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                guard let row else { return }
                SpecStore.shared.updateRow(row) { $0.parts[id] = SpecRowEntry.Part(kind: kind, frame: frame) }
            }
            // It can come back at the same place, and then nobody says again where that is.
            .onAppear { show(true) }
            .onDisappear { show(false) }
    }

    private func show(_ isVisible: Bool) {
        guard let row else { return }
        SpecStore.shared.updateRow(row) { $0.parts[id]?.isVisible = isVisible }
    }
}

/// What a row has said about itself.
struct SpecRowEntry {
    struct Part {
        var kind: String
        var frame: CGRect
        var isVisible = true
    }

    var facts: SpecRowFacts?
    var frame: CGRect?
    var line: CGFloat?
    /// The row that this one is a part of.
    var outer: UUID?
    var parts: [UUID: Part] = [:]
    var isVisible = false

    /// As it is written to the file. A row that decides for itself says here what came out.
    func node(id: UUID) -> SpecRowNode? {
        guard isVisible, let facts, let frame else { return nil }
        let isCentered = line.map { abs($0 - frame.midY) < 0.5 } ?? false
        return SpecRowNode(
            id: id,
            outer: outer,
            frame: SpecStore.list(frame),
            placement: facts.placement == "alone" ? (isCentered ? "centered" : "fromTop") : facts.placement,
            reason: facts.reason,
            parts: parts.values
                .filter(\.isVisible)
                .sorted { ($0.frame.minY, $0.frame.minX, $0.kind) < ($1.frame.minY, $1.frame.minX, $1.kind) }
                .map { SpecRowNode.Part(kind: $0.kind, frame: SpecStore.list($0.frame)) }
        )
    }
}

struct SpecRowNode: Encodable {
    struct Part: Encodable {
        var kind: String
        var frame: [Double]
    }

    var id: UUID
    var outer: UUID?
    var frame: [Double]
    var placement: String
    var reason: String?
    var parts: [Part]
}
#endif
