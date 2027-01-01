import SwiftUI

/// Whole screens that iOS draws alone, with nothing of ours: no component, no number and no colour. They are not a
/// component. The measures of the specifications compare our own screens with them on every device. Only `above-cards`,
/// `below-cards` and the two with `grey-buttons` have a fixed row of ours, to measure it on the same pages.
enum IOSLayoutExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "groups-inline": GroupsPage(display: .inline)
        case "groups-large": GroupsPage(display: .large)
        case "search-under-title": SearchPage(display: .large)
        case "search-under-title-inline": SearchPage(display: .inline)
        case "search-above-title": SearchPage(display: .inline, isTitled: true)
        case "above-cards": AboveCardsPage()
        case "below-cards": BelowCardsPage()
        case "grey-buttons": GreyButtonsPage()
        case "grey-buttons-column": GreyButtonsPage(isInColumn: true)
        default: MissingExample(id: id)
        }
    }
}
