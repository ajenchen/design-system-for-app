import QuartzCore
import SpecRecorder
import SwiftUI

/// The last row of a list that loads page by page. It loads by itself when people reach it, offers to try again after a
/// failure, and is gone after the last page. Rules: LoadMoreRow.spec.md.
public struct LoadMoreRow: View {
    private struct Trigger: Equatable {
        var isVisible: Bool
        var hasMore: Bool
        var pages: Int
    }

    private let hasMore: Bool
    private let load: @MainActor () async throws -> Void

    @State private var isVisible = false
    @State private var isLoading = false
    @State private var hasFailed = false
    /// Loaded by this row.
    @State private var pages = 0

    /// - Parameters:
    ///   - hasMore: Whether the last answer said that there is another page.
    ///   - load: Loads one page and adds it to the list. Throw to let people try again.
    public init(hasMore: Bool, load: @escaping @MainActor () async throws -> Void) {
        self.hasMore = hasMore
        self.load = load
    }

    public var body: some View {
        if hasMore {
            content
                // VoiceOver leaves the row that was there and goes on with the new rows in its place.
                .id(pages)
                .spec(
                    "LoadMoreRow",
                    tokens: hasFailed ? [.font(.headline), .foreground("Color(.label)", Color(.label))] : [],
                    usage: "LoadMoreRow(hasMore: …) { try await … }"
                )
                .onAppear { isVisible = true }
                .onDisappear { isVisible = false }
                .task(id: Trigger(isVisible: isVisible, hasMore: hasMore, pages: pages)) {
                    // The rows that just came in first have to push this one away, or it would load page after page.
                    let move = Duration.seconds(CATransaction.animationDuration())
                    guard isVisible, hasMore, (try? await Task.sleep(for: move)) != nil else { return }
                    start()
                }
        }
    }

    private var state: ContentState {
        hasFailed ? .failed(word("無法載入更多")) : .loading(word("正在載入項目"))
    }

    /// One row all the time. If the one that loads would go away and another one come, that one would load at once.
    private var content: some View {
        ZStack {
            if hasFailed {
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
            Button(word("再試一次")) { start() }.touchTarget()
        }
        .frame(maxWidth: .infinity)
    }

    /// Goes on when the row scrolls out of sight. Stopping would load the same page twice.
    private func start() {
        guard !isLoading else { return }
        isLoading = true
        hasFailed = false
        Task {
            do {
                try await load()
                pages += 1
                AccessibilityNotification.LayoutChanged().post()
            } catch {
                hasFailed = true
            }
            isLoading = false
        }
    }
}

private extension CGFloat {
    /// `loadmorerow-action-gap`.
    static let wordsToAction: CGFloat = 11
}
