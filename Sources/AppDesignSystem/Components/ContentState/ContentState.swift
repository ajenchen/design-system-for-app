import SpecRecorder
import SwiftUI

/// Why a screen or a section has no content to show. Rules: ContentState.spec.md.
public struct ContentState: Equatable, Sendable {
    enum Kind: String {
        case ready, loading, empty, noSearchResults, offline, failed, noPermission, notFound
    }

    let kind: Kind
    let title: String
    var description: String?
    var systemImage: String?
}

public extension ContentState {
    /// The content is there.
    static let ready = ContentState(kind: .ready, title: "")

    /// Name what is on its way: `.loading("正在載入器材")`.
    static func loading(_ title: LocalizedStringResource) -> ContentState {
        loading(String(localized: title))
    }

    @_disfavoredOverload
    static func loading(_ title: String) -> ContentState {
        ContentState(kind: .loading, title: title)
    }

    /// Nothing yet, or nothing left after a filter.
    ///
    /// - Parameter systemImage: For a whole screen. One section says it in words alone.
    static func empty(
        _ title: LocalizedStringResource, systemImage: String? = nil, description: LocalizedStringResource? = nil
    ) -> ContentState {
        empty(
            String(localized: title), systemImage: systemImage, description: description.map { String(localized: $0) }
        )
    }

    @_disfavoredOverload
    static func empty(_ title: String, systemImage: String? = nil, description: String? = nil) -> ContentState {
        ContentState(kind: .empty, title: title, description: description, systemImage: systemImage)
    }

    /// Nothing matches the text in the search field. The words come from iOS.
    static func noSearchResults(_ searchText: String) -> ContentState {
        ContentState(kind: .noSearchResults, title: searchText, systemImage: "magnifyingglass")
    }

    static var offline: ContentState {
        ContentState(
            kind: .offline,
            title: word("沒有網際網路連線", in: "ContentState"),
            description: word("連上網路後再試一次。"),
            systemImage: "wifi.slash"
        )
    }

    static func failed(
        _ title: LocalizedStringResource, description: LocalizedStringResource? = nil
    ) -> ContentState {
        failed(String(localized: title), description: description.map { String(localized: $0) })
    }

    @_disfavoredOverload
    static func failed(_ title: String, description: String? = nil) -> ContentState {
        ContentState(kind: .failed, title: title, description: description, systemImage: "exclamationmark.triangle")
    }

    static func noPermission(
        _ title: LocalizedStringResource, description: LocalizedStringResource? = nil
    ) -> ContentState {
        noPermission(String(localized: title), description: description.map { String(localized: $0) })
    }

    @_disfavoredOverload
    static func noPermission(_ title: String, description: String? = nil) -> ContentState {
        ContentState(kind: .noPermission, title: title, description: description, systemImage: "lock")
    }

    /// It was removed, or the link is wrong.
    static func notFound(
        _ title: LocalizedStringResource, description: LocalizedStringResource? = nil
    ) -> ContentState {
        notFound(String(localized: title), description: description.map { String(localized: $0) })
    }

    @_disfavoredOverload
    static func notFound(_ title: String, description: String? = nil) -> ContentState {
        ContentState(kind: .notFound, title: title, description: description, systemImage: "questionmark.square.dashed")
    }
}

private extension ContentState {
    var canRetry: Bool { kind == .offline || kind == .failed }

    /// What VoiceOver says when the state changes.
    var spokenTitle: String? {
        switch kind {
        case .ready: nil
        case .noSearchResults: word("沒有結果", in: "ContentState")
        default: title
        }
    }

    var usage: String {
        switch kind {
        case .ready, .offline: ".\(kind.rawValue)"
        case .empty: ".empty(\"\(title)\"\(systemImage.map { ", systemImage: \"\($0)\"" } ?? ""))"
        default: ".\(kind.rawValue)(\"\(title)\")"
        }
    }
}

public extension View {
    /// Shows in the middle of this list or screen why it is empty. A list must have no rows then. Bars, search,
    /// `refreshable` goes after it, so that it stays in reach. For one section use `ContentStateRow`.
    ///
    /// - Parameters:
    ///   - actions: The next step, such as adding the first thing or clearing the filters.
    ///   - retry: Shown as 再試一次, instead of the actions, while the device is offline or after loading failed.
    ///     Offline it also runs by itself, as soon as there is a network again.
    func contentState<Actions: View>(
        _ state: ContentState,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        retry: (@MainActor () async -> Void)? = nil
    ) -> some View {
        overlay { ContentStateScreen(state: state, retry: retry, actions: actions()) }
    }
}

private struct ContentStateScreen<Actions: View>: View {
    let state: ContentState
    let retry: (@MainActor () async -> Void)?
    let actions: Actions

    var body: some View {
        ZStack {
            if state.kind != .ready {
                content.spec("ContentState", label: state.title, usage: ".contentState(\(state.usage))")
            }
        }
        .animation(.default, value: state)
        .announces(state)
    }

    @ViewBuilder
    private var content: some View {
        switch state.kind {
        case .loading: ProgressView(state.title).scenePadding(.horizontal)
        case .noSearchResults: ContentUnavailableView.search(text: state.title)
        default: unavailable
        }
    }

    private var unavailable: some View {
        ContentUnavailableView {
            Label {
                Text(state.title)
            } icon: {
                if let systemImage = state.systemImage { Image(systemName: systemImage) }
            }
        } description: {
            if let description = state.description { Text(description) }
        } actions: {
            ActionsToTouch {
                if state.canRetry {
                    if let retry {
                        RetryButton(failure: state.title, isOffline: state.kind == .offline, retry: retry)
                    }
                } else {
                    actions
                }
            }
        }
    }
}

/// What can be touched of one action lies over its words and takes no room, so it stands where iOS puts it. Two would
/// lie over each other there: each takes its own 44 points then, one right below the other, as near to the 15 of iOS
/// between the words as 44 points allow. `testActionsDoNotOverlap`.
private struct ActionsToTouch<Actions: View>: View {
    @ViewBuilder let actions: Actions

    var body: some View {
        Group(subviews: actions.touchTarget()) { actions in
            if actions.count > 1 {
                VStack(spacing: 0) { ForEach(actions) { $0.frame(minHeight: .touchTarget) } }
            } else {
                actions.first
            }
        }
    }
}

/// The same states in a `Section`, for a page where the other sections have something to show: a row that says it, and
/// the next step as a row of its own below, as Settings does it for a battery that it cannot check.
public struct ContentStateRow<Actions: View>: View {
    private let state: ContentState
    private let retry: (@MainActor () async -> Void)?
    private let actions: Actions
    /// A section that has something to show keeps the ground of its other rows.
    private var isBelowOtherRows = false

    /// - Parameters:
    ///   - actions: The next step, a `Button` or a `Link`.
    ///   - retry: Shown as 再試一次, instead of the actions, while the device is offline or after loading failed.
    ///     Offline it also runs by itself, as soon as there is a network again.
    public init(
        _ state: ContentState,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        retry: (@MainActor () async -> Void)? = nil
    ) {
        self.state = state
        self.retry = retry
        self.actions = actions()
    }

    /// The last row of a section that has something to show.
    func belowOtherRows() -> Self {
        var row = self
        row.isBelowOtherRows = true
        return row
    }

    public var body: some View {
        if state.kind != .ready {
            row
                .announces(state)
                .spec(
                    "ContentStateRow",
                    label: title,
                    tokens: tokens,
                    usage: "ContentStateRow(\(state.usage))"
                )
                // The card of a section without content is grey in Health, the others are white: `health-root`,
                // `health-profile`. It is this colour of iOS: `contentstate-empty-ground`. It has to be the last: the
                // list does not see it behind the two above.
                .listRowBackground(isEmptySection ? Color(.tertiarySystemFill) : nil)
            if !state.canRetry {
                actions
            } else if let retry {
                RetryButton(failure: state.title, isOffline: state.kind == .offline, retry: retry)
            }
        }
    }

    private var title: String { state.spokenTitle ?? "" }

    private var isEmptySection: Bool { !isBelowOtherRows && [.empty, .loading].contains(state.kind) }

    /// The words say what did not load, as in Settings. Only a lock stands before them.
    private var systemImage: String? { state.canRetry || state.kind == .empty ? nil : state.systemImage }

    private var tokens: [SpecToken] {
        switch state.kind {
        case .loading: []
        case .empty: [.font(.body), .foreground("Color(.secondaryLabel)", Color(.secondaryLabel))]
        default:
            [.font(.body), .foreground("Color(.label)", Color(.label))]
                + (systemImage == nil ? [] : [.spacing("ContentStateRow.gap", RowMetrics.pictureToText)])
        }
    }

    @ViewBuilder
    private var row: some View {
        if state.kind == .loading {
            // The spinner alone in the middle, as in a section of Health: `health-profile`.
            ProgressView()
                .accessibilityLabel(title)
                .frame(maxWidth: .infinity, minHeight: isBelowOtherRows ? nil : .sectionOnItsWay)
        } else {
            words.accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var words: some View {
        let texts = Group {
            Text(title)
            if let description = state.description { Text(description) }
        }
        if let systemImage {
            Label {
                texts
            } icon: {
                Image(systemName: systemImage)
                    // It only says something, so it has the colour of the text, as when News has no network:
                    // `offline-news-tab-2-after`. The main colour is for what can be tapped.
                    .foregroundStyle(Color(.label))
                    .accessibilityHidden(true)
            }
            .labelStyle(LoneRowLabelStyle())
        } else {
            // Grey when there is nothing, as in a section of Health: `health-root`.
            RowStack(.alone) {
                RowTexts(content: texts.foregroundStyle(Color(state.kind == .empty ? .secondaryLabel : .label)))
            }
        }
    }
}

private extension CGFloat {
    /// The card of a section that is on its way is 96 high in Health, 15 of it above and below the content:
    /// `contentstate-loading-height`.
    static let sectionOnItsWay: CGFloat = 66
}

extension View {
    /// VoiceOver hears that the state changed: its title, or the description when only that is new. What is there when
    /// the screen opens is read like everything else.
    func announces(_ state: ContentState) -> some View {
        onChange(of: state) { before, now in
            guard let title = now.spokenTitle else { return }
            if title != before.spokenTitle {
                AccessibilityNotification.Announcement(title).post()
            } else if let description = now.description, description != before.description {
                AccessibilityNotification.Announcement(description).post()
            }
        }
    }
}
