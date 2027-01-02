import SwiftUI

/// What is chosen and what choosing does. The parts of the library that build on `SelectionList` make their own.
struct SelectionChoices<Item: Identifiable> {
    var chosen: Set<Item.ID>
    var limit: Int?
    var takesOne = false
    /// The choice of nothing, 「無」, for one that may stay empty.
    var none: String?
    /// How many can be chosen, for the title bar.
    var most: String?
    var isEnabled: (Item) -> Bool = { _ in true }
    var choose: (Item) -> Void
    var chooseNone: () -> Void = {}

    /// Of several, what is chosen can always be taken back: at the limit, and when it cannot be chosen any more.
    func canChoose(_ item: Item) -> Bool {
        if !takesOne, chosen.contains(item.id) { return true }
        return isEnabled(item) && limit.map { chosen.count < $0 } ?? true
    }
}

/// What says that a row is chosen.
enum SelectionMark {
    /// One of all: a checkmark at the end, as in a `Picker`.
    case checkmark
    /// Any number: a circle in front, as in the list of calendars and in the contact picker of iOS.
    case circle
}

/// One choice: its content, and whether it is chosen.
struct SelectionRow<Content: View>: View {
    var mark = SelectionMark.checkmark
    let isChosen: Bool
    let isEnabled: Bool
    let choose: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        // A disabled button would pale all of it. In the contact picker only the words do, not circle and picture.
        button
            .allowsHitTesting(isEnabled)
            .accessibilityHidden(!isEnabled)
            .overlay {
                // VoiceOver finds a disabled button in the same place, and says that it is one.
                if !isEnabled { Color.clear.accessibilityRepresentation { button.disabled(true) } }
            }
    }

    private var button: some View {
        Button {
            if isEnabled { choose() }
        } label: {
            RowStack {
                if mark == .circle { SelectionCircle(isFilled: isChosen).rowPart(.picture) }
                content
                    .foregroundStyle(isEnabled ? .primary : .tertiary)
                    .environment(\.rowIsAvailable, isEnabled)
                    .rowPart(.content)
                if mark == .checkmark { SelectionCheckmark().opacity(isChosen ? 1 : 0).rowPart(.checkmark) }
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Drawn like the circle of iOS where people choose several. The one that the edit mode of a `List` has cannot be used
/// here: a chosen row gets a ground there, the accent colour when the page opens and grey after a touch:
/// `selectionlist-unavailable-ios-touched`. With another ground its circle loses its colour.
private struct SelectionCircle: View {
    let isFilled: Bool

    /// Between the edge of the row and the distance to the text: `selectionlist-row-to-name`.
    @ScaledMetric(relativeTo: .title) private var room: CGFloat = 24
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // No higher than a line, so that a row does not grow because of it.
        Text(verbatim: " ")
            .frame(width: room)
            .overlay { circle.imageScale(typeSize.scaleOfRowSymbol) }
            .font(.body)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var circle: some View {
        if isFilled {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.white, .tint)
        } else {
            Image(systemName: "circle").foregroundStyle(Color(.tertiaryLabel))
        }
    }
}

/// Drawn like the checkmark of an inline `Picker`, which can stand in the same form. It keeps its room when nothing is
/// chosen, so that the text does not move.
private struct SelectionCheckmark: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Between the checkmark of an inline `Picker` and the end of the text area of its row: `checkmark-to-edge`.
    private var checkmarkToRowEnd: CGFloat {
        if typeSize >= .accessibility3 { return 1 }
        return typeSize.isAccessibilitySize ? 0 : 2
    }

    var body: some View {
        Image(systemName: "checkmark")
            .fontWeight(.semibold)
            .imageScale(typeSize >= .accessibility3 ? .small : .medium)
            .foregroundStyle(.tint)
            .padding(.trailing, checkmarkToRowEnd)
            .accessibilityHidden(true)
    }
}

/// An item with the items inside it, open or closed.
struct SelectionBranch<Item: Identifiable, Content: View>: View {
    let item: Item
    let children: KeyPath<Item, [Item]?>
    @Binding var expanded: Set<Item.ID>
    /// The row, and whether there are items inside.
    @ViewBuilder let content: (Item, Bool) -> Content

    var body: some View {
        if let inside = item[keyPath: children] {
            DisclosureGroup(isExpanded: isOpen) {
                ForEach(inside) { item in
                    SelectionBranch(item: item, children: children, expanded: $expanded, content: content)
                }
            } label: {
                content(item, true)
            }
        } else {
            content(item, false)
        }
    }

    private var isOpen: Binding<Bool> {
        Binding { expanded.contains(item.id) } set: {
            if $0 { expanded.insert(item.id) } else { expanded.remove(item.id) }
        }
    }
}

/// What a `SelectionList` looks like.
enum SelectionLook {
    /// As iOS draws a list in that place.
    case native
    /// As iOS lists people to choose from, `peoplepicker-ios-chosen`: no cards, and only the circle says who is chosen.
    case contacts

    /// Above and below the picture of a person: `peoplepicker-row-height`.
    static let aboveAndBelowPerson: CGFloat = 16
    /// From the title of a section to the line below it: `peoplepicker-title-to-picture`.
    static let belowTitle: CGFloat = 6
}

extension List {
    @MainActor @ViewBuilder
    func styled(as look: SelectionLook) -> some View {
        switch look {
        case .native: self
        // `peoplepicker-ios-chosen`. On the first page of a sheet on iPad iOS makes only the rows white, and no more the titles
        // between them.
        case .contacts: listStyle(.plain).listSectionSpacing(0).background(Color(.systemBackground))
        }
    }
}

/// Among people a line stands below the title of a section, and none below the last person: `peoplepicker-ios-chosen`.
extension View {
    func sectionTitle(as look: SelectionLook) -> some View {
        listRowInsets(.bottom, look == .contacts ? SelectionLook.belowTitle : nil)
    }

    func sectionLines(hasTitle: Bool, as look: SelectionLook) -> some View {
        listSectionSeparator(look == .contacts && hasTitle ? .visible : .automatic, edges: .top)
            .listSectionSeparator(look == .contacts ? .hidden : .automatic, edges: .bottom)
    }

    func lineBelow(isLast: Bool, as look: SelectionLook) -> some View {
        listRowSeparator(look == .contacts && isLast ? .hidden : .automatic, edges: .bottom)
    }
}
