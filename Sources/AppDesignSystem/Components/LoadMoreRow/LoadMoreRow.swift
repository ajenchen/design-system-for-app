import QuartzCore
import SpecRecorder
import SwiftUI

/// The last row of a list that loads page by page. It loads by itself when people reach it, offers to try again after a
/// failure, and is gone after the last page. Rules: LoadMoreRow.spec.md.
public struct LoadMoreRow: View {
    private struct Trigger: Equatable {
        var visible: Int?
        var hasMore: Bool
        var pages: Int
    }

    private let hasMore: Bool
    private let load: @MainActor () async throws -> Void

    /// The page whose row is on the screen. The next one may appear before the last one is gone.
    @State private var visible: Int?
    @State private var loader = PageLoader()

    /// - Parameters:
    ///   - hasMore: Whether the last answer said that there is another page.
    ///   - load: Loads one page and adds it to the list. Throw to let people try again, and when the task is cancelled,
    ///     as `URLSession` does by itself: then a new row loads this page.
    public init(hasMore: Bool, load: @escaping @MainActor () async throws -> Void) {
        self.hasMore = hasMore
        self.load = load
    }

    public var body: some View {
        if hasMore {
            content
                .spec(
                    "LoadMoreRow",
                    tokens: loader.hasFailed ? [.font(.headline), .foreground("Color(.label)", Color(.label))] : [],
                    usage: "LoadMoreRow(hasMore: …) { try await … }"
                )
                .onAppear { [page = loader.pages] in visible = page }
                .onDisappear { [page = loader.pages] in if visible == page { visible = nil } }
                // VoiceOver leaves the row that was there and goes on with the new rows in its place. What is above belongs to
                // one page: outside, iOS would not say that the next row is there, and a short page would be the last.
                .id(loader.pages)
                .task(id: Trigger(visible: visible, hasMore: hasMore, pages: loader.pages)) {
                    // The rows that just came in first have to push this one away, or it would load page after page.
                    let move = Duration.seconds(CATransaction.animationDuration())
                    guard visible == loader.pages, hasMore, (try? await Task.sleep(for: move)) != nil else { return }
                    loader.start(load)
                }
        }
    }

    private var state: ContentState {
        loader.hasFailed ? .failed(word("無法載入更多")) : .loading(word("正在載入項目"))
    }

    /// One row all the time. If the one that loads would go away and another one come, that one would load at once.
    private var content: some View {
        ZStack {
            if loader.hasFailed {
                failure
            } else {
                ContentStateRow(state).belowOtherRows()
            }
        }
        .announces(state)
    }

    /// The words are those at the end of a list in News, the action below them is that of Shortcuts:
    /// `offline-news-start-end`, `offline-shortcuts-gallery`.
    private var failure: some View {
        VStack(spacing: .wordsToAction) {
            Text(state.title)
                .font(.headline)
                .multilineTextAlignment(.center)
            Button(word("再試一次")) { loader.start(load) }.touchTarget()
        }
        .frame(maxWidth: .infinity)
    }
}

/// Loads as long as its row exists, also out of sight. A list can throw such a row away and make a new one later. What
/// the first one was loading ends with it, or the same page would come twice.
@MainActor
@Observable
private final class PageLoader {
    private(set) var hasFailed = false
    /// Loaded by this row.
    private(set) var pages = 0
    @ObservationIgnored private var task: Task<Void, Never>?

    func start(_ load: @escaping @MainActor () async throws -> Void) {
        guard task == nil else { return }
        hasFailed = false
        task = Task { [weak self] in
            do {
                try await load()
                self?.pages += 1
                AccessibilityNotification.LayoutChanged().post()
            } catch {
                self?.hasFailed = true
            }
            self?.task = nil
        }
    }

    deinit { task?.cancel() }
}

private extension CGFloat {
    /// `loadmorerow-action-gap`.
    static let wordsToAction: CGFloat = 11
}
