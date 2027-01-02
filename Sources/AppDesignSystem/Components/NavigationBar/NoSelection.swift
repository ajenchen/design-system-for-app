import SpecRecorder
import SwiftUI

/// The column beside a list while nothing in it is open: one sentence, such as `NoSelection("未選取器材")`. When that is:
/// NavigationBar.spec.md.
public struct NoSelection: View {
    private let title: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.horizontalSizeClass) private var width

    public init(_ title: LocalizedStringResource) {
        self.init(String(localized: title))
    }

    @_disfavoredOverload
    public init(_ title: String) {
        self.title = title
    }

    public var body: some View {
        // Grey as in Contacts: wide-contacts-list-chosen. A list with cards has that ground too, so the column keeps
        // its colour when one opens here.
        ContentUnavailableView { Text(title) }.background(Color(.systemGroupedBackground))
            .spec("NavigationBar", label: title, usage: "NoSelection(\"\(title)\")")
            .onChange(of: width, initial: true) {
                trialLog.append("empty:\(width == .compact ? "small" : "large")\(isPresented ? "P" : "")")
                if trialWay == 5 || trialWay == 6, width == .compact, isPresented { dismiss() }
                if trialWay == 8, width == .compact { dismiss() }
            }
            .task(id: width) {
                guard trialWay == 9, width == .compact else { return }
                try? await Task.sleep(for: .milliseconds(100))
                trialLog.append("later\(isPresented ? "P" : "")\(Task.isCancelled ? "X" : "")")
                if !Task.isCancelled, isPresented { dismiss() }
            }
            .onDisappear { trialLog.append("empty gone") }
    }
}
