import SpecRecorder
import SwiftUI
import UIKit

/// A row: a text, and what stands before and after it. Every part says with `.rowPart(…)` what it is, and where each
/// part stands is written only here. Rules: 「一列的排法」 in Layout.spec.md.
struct RowStack<Content: View>: View {
    private let placement: RowStackPlacement
    private let isUnread: Bool?
    private let content: Content

    @State private var cell = RowCell()
    @Environment(\.rowPlacement) private var rowPlacement
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.editMode) private var editMode
    @Environment(\.isInRow) private var isInRow
    @Environment(\.listEnvironment) private var list
    @Environment(\.isRowEndHidden) private var isRowEndHidden

    /// - Parameter isUnread: In a list of what people receive and have to read: every row leaves room for the dot, and
    ///   `true` puts it there.
    init(_ placement: RowStackPlacement = .asInList, isUnread: Bool? = nil, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.isUnread = isUnread
        self.content = content()
    }

    var body: some View {
        let arrangement = arrangement
        let _ = tellList()
        RowLayout(arrangement: arrangement, roomOfArrow: isInRow || isEditing ? 0 : cell.roomOfArrow) {
            content
                .environment(\.isInRow, true)
                // The grip stands at the end alone, as in iOS.
                .environment(\.isRowEndHidden, isRowEndHidden || isEditing && cell.hasGrip)
        }
        .overlay(alignment: Alignment(horizontal: .leading, vertical: .rowTouch)) {
            if isUnread == true, UnreadDot.inset(in: list) > 0 { UnreadDot() }
        }
        .padding(.leading, isUnread == nil ? 0 : UnreadDot.inset(in: list))
        .onGround(of: $cell)
        .specRow(placement: "\(arrangement)", reason: reason, line: .rowName)
        .rowAccessories(at: arrangement == .centered || isInRow ? nil : .rowTouch)
        // iOS puts the arrow of a link at the middle of its label, so this says where the middle is.
        .alignmentGuide(VerticalAlignment.center) { $0[.rowName] }
    }

    private func tellList() {
        guard isUnread != nil, !isInRow else { return }
        let inset = UnreadDot.inset(in: list)
        if inset == 0 { TrialLog.say("BODY without a list: kind \(list.rawValue), dimmed \(cell.isDimmed), filled \(cell.isFilled)") }
    }

    /// For the check of the rows: who said that this one does not stand in the middle.
    private var reason: String? {
        guard arrangement != .centered else { return nil }
        return dynamicTypeSize.isAccessibilitySize ? "size" : placement == .asInList ? "list" : "row"
    }

    private var isEditing: Bool { editMode?.wrappedValue.isEditing == true }

    private var arrangement: RowLayout.Arrangement { placement.arrangement(in: rowPlacement, at: dynamicTypeSize) }
}

enum RowStackPlacement {
    /// As `.rows(…)` says it for the whole list or section.
    case asInList
    /// A row that has no others to line up with, such as a section that failed to load: from the top only when its own
    /// text needs it.
    case alone
    /// Always from the top, such as a comment or a notice.
    case fromTop

    fileprivate func arrangement(in list: RowPlacement, at size: DynamicTypeSize) -> RowLayout.Arrangement {
        if size.isAccessibilitySize { return .stacked }
        return switch self {
        case .asInList: list == .centered ? .centered : .fromTop
        case .alone: .alone
        case .fromTop: .fromTop
        }
    }
}

extension View {
    /// Puts the arrow that iOS draws for a link on the first line of a row whose name is set in `.body`; with `nil` it
    /// stays where it is. Write it last: in one side of an `if`, and `.spec` is one, the arrow does not hear it:
    /// `testWhatIsReadStandsOnTheFirstLine`.
    func linkArrow(as placement: RowStackPlacement?) -> some View { modifier(LinkArrow(placement: placement)) }
}

private struct LinkArrow: ViewModifier {
    let placement: RowStackPlacement?
    @Environment(\.rowPlacement) private var rowPlacement
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let arrangement = placement?.arrangement(in: rowPlacement, at: dynamicTypeSize) ?? .centered
        let line = arrangement == .centered ? nil : UIFont.TextStyle.body.font(at: dynamicTypeSize).lineHeight / 2
        content.alignmentGuide(VerticalAlignment.center) { line ?? $0[VerticalAlignment.center] }
    }
}

/// What something in a `RowStack` is. That decides where it stands.
enum RowPart {
    /// What people recognise the row by, and a number or a mark beside it.
    case picture
    /// The first line. In a centred list it is cut so that the row keeps its height.
    case name
    /// Content that somebody else gives, instead of a name: it is never cut, and it may be a row itself.
    case content
    /// Below the name.
    case note
    /// Read: a time, an amount, a face. It belongs to the name.
    case supplement
    /// A supplement that goes below the name when it would leave the name less than half of the width.
    case tag
    /// Read: what the name is about, such as 週六 for 場次. Below the name when both do not fit in one line.
    case value
    /// Read: whether the row is chosen. It stays beside the largest text.
    case checkmark
    /// Touched: a button for this row.
    case control
    /// Touched: a switch. As in iOS it does not make the row higher, and it stays beside the largest text.
    case toggle
}

extension View {
    /// Says what this is in a `RowStack`. Write it last: a frame around it hides it.
    func rowPart(_ part: RowPart) -> some View { modifier(RowPartMark(part: part)) }
}

private struct RowPartMark: ViewModifier {
    let part: RowPart
    @Environment(\.isRowEndHidden) private var isRowEndHidden

    func body(content: Content) -> some View {
        if !(isRowEndHidden && part.isAtEnd) {
            content.specRowPart("\(part)").layoutValue(key: RowPartKey.self, value: part)
        }
    }
}

extension RowPart {
    /// Whether it stands after the text.
    var isAtEnd: Bool {
        switch self {
        case .picture, .name, .content, .note: false
        case .supplement, .tag, .value, .checkmark, .control, .toggle: true
        }
    }
}

struct RowPartKey: LayoutValueKey {
    static let defaultValue = RowPart.note
}

extension VerticalAlignment {
    /// The middle of the first line of a row, where what is read stands.
    static let rowName = VerticalAlignment(RowName.self)
    /// The middle of the picture of a row, or of the first line when there is none, where what is touched stands.
    static let rowTouch = VerticalAlignment(RowTouch.self)
    /// Only a row that stands from the top has it, so that a row around it knows.
    static let rowTop = VerticalAlignment(RowTop.self)

    private enum RowName: AlignmentID {
        /// Of lines that stand in the middle of something, the middle of the first.
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            (context.height - context[.lastTextBaseline] + context[.firstTextBaseline]) / 2
        }
    }

    private enum RowTouch: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[.rowName] }
    }

    private enum RowTop: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { 0 }
    }
}

extension EnvironmentValues {
    /// How the rows of this list or section stand.
    @Entry var rowPlacement = RowPlacement.centered
    /// Whether this is a part of a row.
    @Entry var isInRow = false
    /// Whether the grip for moving the row has taken the place at the end.
    @Entry fileprivate var isRowEndHidden = false
}

extension UIFont.TextStyle {
    func font(at size: DynamicTypeSize) -> UIFont {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        return UIFont.preferredFont(forTextStyle: self, compatibleWith: traits)
    }
}
