import SpecRecorder
import SwiftUI

/// The column beside a list while nothing in it is open: one sentence, such as `NoSelection("未選取器材")`. With
/// `.keepsRows` it goes back to the list by itself on a small display. When that is: NavigationBar.spec.md.
public struct NoSelection: View {
    private let title: String
    @Environment(\.emptyPage) private var page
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
            .onChange(of: isPresented && width == .compact && page?.hasNothingOpen == true, initial: true) { _, liesOnTheList in
                trialLog.append("empty\(width == .compact ? "S" : "L")\(isPresented ? "P" : "")\(page?.hasNothingOpen == true ? "N" : "")")
                if trialWay >= 10, liesOnTheList, page?.leave() == true { trialLog.append("dismiss"); dismiss() }
                if trialWay == 5, liesOnTheList { dismiss() }
            }
    }
}
