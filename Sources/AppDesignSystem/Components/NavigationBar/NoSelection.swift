import SpecRecorder
import SwiftUI

/// TRIAL: which way is tried.
nonisolated(unsafe) public var trialWay = 0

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
                print("TRIAL empty \(width == .compact ? "small" : "large") \(isPresented)")
                if trialWay == 5, width == .compact, isPresented { dismiss() }
            }
            .task(id: width) {
                guard trialWay == 9, width == .compact else { return }
                try? await Task.sleep(for: .milliseconds(100))
                if !Task.isCancelled, isPresented { dismiss() }
            }
    }
}
