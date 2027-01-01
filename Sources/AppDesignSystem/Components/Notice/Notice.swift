import SpecRecorder
import SwiftUI

/// Something here is not in order, and it stays until somebody deals with it: the rows with which Settings says that
/// a battery needs service. Put it in a `Section` of its own. Rules: Notice.spec.md.
public struct Notice<Actions: View>: View {
    private let title: String
    private let state: String?
    private let message: String?
    private let retry: (@MainActor () async -> Void)?
    private let actions: Actions

    /// - Parameters:
    ///   - state: How it stands, at the end of the title's line, such as 尚未同步.
    ///   - actions: The next step. Every button is a row.
    ///   - retry: A row 再試一次, for something that failed in the background.
    public init(
        _ title: LocalizedStringResource,
        state: LocalizedStringResource? = nil,
        message: LocalizedStringResource? = nil,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        retry: (@MainActor () async -> Void)? = nil
    ) {
        self.init(
            String(localized: title), state: state.map { String(localized: $0) },
            message: message.map { String(localized: $0) }, actions: actions, retry: retry
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        state: String? = nil,
        message: String? = nil,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        retry: (@MainActor () async -> Void)? = nil
    ) {
        self.title = title
        self.state = state
        self.message = message
        self.retry = retry
        self.actions = actions()
    }

    public var body: some View {
        words
        if let retry { RetryButton(failure: failure, retry: retry) }
        actions
    }

    /// The title alone can be only the name of the thing.
    private var failure: String { [title, state].compactMap(\.self).joined(separator: "，") }

    private var words: some View {
        RowStack(.fromTop) {
            Text(title)
                .font(.headline)
                .rowPart(.content)
            if let state {
                Text(state)
                    .foregroundStyle(RowStyle.value)
                    .rowPart(.value)
            }
            if let message {
                Text(message)
                    .font(.subheadline)
                    .rowPart(.note)
            }
        }
        .accessibilityElement(children: .combine)
        .specContent()
        .spec(
            "Notice",
            label: title,
            tokens: [
                .font(.headline),
                .foreground("Color(.label)", Color(.label)),
                .spacing("RowMetrics.titleToNote", RowMetrics.titleToNote),
            ],
            usage: usage
        )
    }

    private var usage: String {
        var arguments = ["\"\(title)\""]
        if let state { arguments.append("state: \"\(state)\"") }
        if let message { arguments.append("message: \"\(message)\"") }
        return "Notice(\(arguments.joined(separator: ", ")))"
            + (Actions.self == EmptyView.self ? "" : " { Button(…) }")
            + (retry == nil ? "" : " retry: { … }")
    }
}
