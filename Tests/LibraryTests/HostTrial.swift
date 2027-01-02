@testable import AppDesignSystem
import SwiftUI
import XCTest

/// Trial, not for the work branch: what a list shows when something is taken out of it as the page appears.
@MainActor
final class HostTrial: XCTestCase {
    struct Thing: Identifiable, Hashable { let id: String }

    enum Way: String, CaseIterable {
        case plain, reader, readerNotAnimated, readerWithoutTabs, readerAround, readerOnList, readerInTask, readerLater
        case plainWithUndo, readerWithUndo, readerWithUndoReadOutside, readerWithReadOutside

        var hasReader: Bool { rawValue.hasPrefix("reader") }
        var hasUndo: Bool { rawValue.contains("WithUndo") }
    }

    private struct Page: View {
        let way: Way
        @State private var items = (1...8).map { Thing(id: "列\($0)") }
        @State private var undos = Undos()

        var body: some View {
            if way == .readerWithoutTabs {
                stack.onAppear { remove("列3") }
            } else {
                TabView {
                    Tab("喜好項目", systemImage: "star") { stack }
                    Tab("借用中", systemImage: "shippingbox") {}
                }
                .onAppear { if ![Way.readerOnList, .readerInTask, .readerLater].contains(way) { remove("列3") } }
                .task { if way == .readerInTask { remove("列3") } }
                .task {
                    guard way == .readerLater else { return }
                    try? await Task.sleep(for: .seconds(1))
                    remove("列3")
                }
            }
        }

        @ViewBuilder private var stack: some View {
            if way == .readerAround {
                ScrollViewReader { _ in NavigationStack { list(items) } }
            } else {
                NavigationStack {
                    if way.rawValue.hasSuffix("ReadOutside") {
                        let items = items
                        ScrollViewReader { _ in list(items) }
                    } else if way.hasReader {
                        ScrollViewReader { _ in list(items) }
                    } else {
                        list(items)
                    }
                }
            }
        }

        private func list(_ items: [Thing]) -> some View {
            List { ForEach(items) { Text($0.id) }.onDelete { _ in } }
                .navigationTitle("喜好項目")
                .toolbar { ToolbarItem(placement: .topBarLeading) { Button("移除") { remove("列5") } } }
                .onAppear { if way == .readerOnList { remove("列3") } }
                .modifier(WithUndo(undos: way.hasUndo ? $undos : nil))
                .onReceive(NotificationCenter.default.publisher(for: HostTrial.another)) { _ in remove("列5") }
        }

        private func remove(_ id: String) {
            if way == .readerNotAnimated {
                items.removeAll { $0.id == id }
            } else if way.hasUndo {
                undos.run("移除") { $items.remove([id]) }
            } else {
                withAnimation { items.removeAll { $0.id == id } }
            }
            print("ROWS \(way), state \(items.count)")
        }
    }

    private struct WithUndo: ViewModifier {
        let undos: Binding<Undos>?

        func body(content: Content) -> some View {
            if let undos { content.undoButton(undos) } else { content }
        }
    }

    static let another = Notification.Name("HostTrial.another")

    func testRows() throws {
        for round in 0..<2 {
            for way in Way.allCases {
                let shown = try Shown(Page(way: way))
                defer { shown.close() }
                func rows() -> [Int] {
                    shown.all(UICollectionView.self).map { list in
                        (0..<list.numberOfSections).map { list.numberOfItems(inSection: $0) }.reduce(0, +)
                    }
                }
                var line = "ROWS \(round) \(way):"
                for wait in [0, 0.5, 2] {
                    Shown.wait(wait)
                    line += " \(rows())"
                }
                NotificationCenter.default.post(name: Self.another, object: nil)
                Shown.wait(1)
                print(line + ", after another \(rows())")
            }
        }
    }
}
