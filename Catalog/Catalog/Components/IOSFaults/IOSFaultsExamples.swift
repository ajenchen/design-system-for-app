import SwiftUI

/// Where our specs say that iOS itself is broken, once each and only with code of iOS. They are not a component: their
/// pictures prove what we work around, and show when Apple has repaired it. Then our own way goes. With `-ours` behind
/// the id the same page has our way in it, so that nothing else differs.
enum IOSFaultsExamples: ExampleSet {
    static func example(_ id: String) -> some View {
        let ending = "-ours"
        let isOurs = id.hasSuffix(ending)
        return page(isOurs ? String(id.dropLast(ending.count)) : id).environment(\.isOurs, isOurs)
    }

    @ViewBuilder
    private static func page(_ id: String) -> some View {
        switch id {
        case "date-too-wide": CompactDates()
        case "slider-bounds": SliderWithBounds()
        case "menu-disabled": DisabledMenu()
        case "field-name": FieldWithoutName()
        case "number-keys": NumberKeys()
        case "chinese-italic": ItalicWords()
        case "chart-height": ChartWithoutHeight()
        default: rows(id)
        }
    }

    @ViewBuilder
    private static func rows(_ id: String) -> some View {
        switch id {
        case "filled-button": FilledButtonInList()
        case "spinner-in-button": SpinnerInFilledButton()
        case "small-button": ButtonsInOneRow()
        case "swipe-largest": SwipeAtLargestText()
        case "swipe-question": SwipeThatAsks(asksOnRow: true)
        case "swipe-question-list": SwipeThatAsks(asksOnRow: false)
        case "writing-in-title": WritingInTitle()
        default: screens(id)
        }
    }

    @ViewBuilder
    private static func screens(_ id: String) -> some View {
        switch id {
        case "search-scopes": ScopesInColumn()
        case "tip-in-toolbar": TipOnTitleBarButton()
        case "tab-accessory": AccessoryOfTabs()
        case "apple-button": AppleButtonInDark()
        default: margins(id)
        }
    }

    @ViewBuilder
    private static func margins(_ id: String) -> some View {
        switch id {
        case "two-fingers": TwoFingersPage()
        case "list-beside-sidebar": ListBesideSidebar()
        case "list-beside-picture": ListBesidePicture()
        case "list-comes-back": ListThatComesBack()
        default: MissingExample(id: id)
        }
    }
}
