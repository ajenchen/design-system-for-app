import SpecRecorder
import SwiftUI

/// The column beside a list while nothing in it is open: one sentence, such as `NoSelection("未選取器材")`. When that is:
/// NavigationBar.spec.md.
public struct NoSelection: View {
    private let title: String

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
    }
}
