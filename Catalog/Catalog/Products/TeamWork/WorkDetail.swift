import AppDesignSystem
import SpecRecorder
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Everything about one item: what has to be done, what people say about it, and what changed.
struct WorkDetail: View {
    private enum Part: String, CaseIterable, Identifiable {
        case content = "詳細資訊"
        case comments = "留言"
        case history = "活動"

        var id: String { rawValue }
    }

    /// Why the item is not there.
    enum Problem {
        case forbidden, failed
    }

    let id: WorkItem.ID
    @State var problem: Problem?
    /// The page of the split view. Every other one lies on the page of another item, and goes back to that one.
    var isFirst = false

    @Environment(WorkStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var part = Part.content
    @State private var parent: WorkItem.ID?
    @FocusState private var focus: WorkText?
    @State private var deletes: Set<WorkItem.ID> = []
    /// What was just deleted here. The page shows it until the page itself is gone.
    @State private var deleted: WorkItem?
    @State private var addsPart = false

    // The size of the title belongs to the page and not to what has come of it: ContentState.spec.md.
    var body: some View { page.navigationBarTitleDisplayMode(.inline) }

    @ViewBuilder private var page: some View {
        @Bindable var store = store
        if let item = store.item(id) ?? deleted, problem == nil {
            Group {
                switch part {
                case .content: WorkContent(item: item, focus: $focus, addsPart: $addsPart)
                case .comments: WorkComments(item: item)
                case .history: WorkHistory(item: item)
                }
            }
            .segmentedBar {
                Picker("內容", selection: $part) {
                    ForEach(Part.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .gesture(FirstTouch(isExpected: store.unasked == id) { store.unasked = nil })
            // VoiceOver goes there without a finger on the page.
            .onChange(of: part) { store.unasked = nil }
            // Behind the bar: in front of it the sheet takes the margins of this page along, 「左右邊距」 in Layout.spec.md.
            .sheet(isPresented: $addsPart) {
                WorkForm(project: item.project, parent: item) { child in
                    withAnimation { store.add(child) }
                }
                .specSurface()
            }
            .navigationTitle(item.title)
            .undoButton($store[undosOn: id]) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: item.link, preview: SharePreview(item.title))
                }
                actions(on: item)
                WorkWritingEnd(focus: $focus)
            }
            .confirmsDeletion(of: $deletes, when: !deletes.isEmpty && hasMenu(item), isFromMore: true) { leave(item) }
            .navigationDestination(item: $parent) { id in WorkDetail(id: id).onAppear { store.read(id) } }
        } else {
            List {}
                .contentState(state, retry: {
                    try? await WorkNetwork.wait()
                    problem = nil
                })
                .navigationTitle(id)
        }
    }

    private var state: ContentState {
        switch problem {
        case .forbidden: .noPermission("只有專案的成員看得到", description: "請專案的負責人把你加進來。")
        case .failed: .failed("無法載入這件工作", description: "伺服器沒有回應，過一會兒再試。")
        // Somebody else deleted it while it was open, or the number in a link is wrong.
        case nil: .notFound("找不到這件工作", description: "連結可能無效，或這件工作已遭刪除。")
        }
    }

    private func follow(_ item: WorkItem) -> some View {
        Toggle("追蹤", systemImage: "bell", isOn: Binding { item.watchers.contains(WorkData.me) } set: { isFollowed in
            let others = item.watchers.filter { $0 != WorkData.me }
            store.edit(id, .watchers, to: isFollowed ? others + [WorkData.me] : others)
        })
    }

    @ViewBuilder private func open(_ larger: WorkItem?) -> some View {
        if let larger {
            Button("前往上層工作", systemImage: larger.kind.symbol) {
                store.unasked = nil
                parent = larger.id
            }
        }
    }

    private func larger(than item: WorkItem) -> WorkItem? { item.parent.flatMap(store.item) }

    /// Three actions make a menu, and one or two stand in the bar by themselves: Menu.spec.md.
    private func hasMenu(_ item: WorkItem) -> Bool { store.canEdit && larger(than: item) != nil }

    @ToolbarContentBuilder private func actions(on item: WorkItem) -> some ToolbarContent {
        if hasMenu(item) {
            MoreMenu {
                Section {
                    follow(item)
                    open(larger(than: item))
                }
                Section { WorkActions.Delete(ids: [id], deleting: $deletes) }
            }
        } else {
            ToolbarItemGroup(placement: .topBarTrailing) {
                follow(item).toggleStyle(.button)
                open(larger(than: item))
                if store.canEdit {
                    WorkActions.Delete(ids: [id], deleting: $deletes, role: nil)
                        .confirmsDeletion(of: $deletes, when: !deletes.isEmpty) { leave(item) }
                }
            }
        }
    }

    private func leave(_ item: WorkItem) {
        deleted = item
        // The first page goes when nothing is chosen any more: `WorkApp`. On iPad `dismiss` can mean the window there:
        // https://developer.apple.com/documentation/swiftui/dismissaction
        if !isFirst { dismiss() }
    }
}

/// Hears the first finger on a page and leaves the touch to what lies there. An item that opened by itself is then one that
/// somebody looks at. https://developer.apple.com/documentation/swiftui/uigesturerecognizerrepresentable
private struct FirstTouch: UIGestureRecognizerRepresentable {
    final class Listener: UIGestureRecognizer {
        var action: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            // It never becomes a gesture, so nothing waits for it.
            state = .failed
            action()
        }
    }

    let isExpected: Bool
    let action: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Listener { Listener() }

    func updateUIGestureRecognizer(_ listener: Listener, context: Context) {
        listener.isEnabled = isExpected
        listener.action = action
    }
}
