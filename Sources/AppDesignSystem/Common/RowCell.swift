import SwiftUI
import UIKit

/// What iOS does with the cell of a row in a list. SwiftUI does not say it.
struct RowCell: Equatable {
    /// Whether iOS fills it with the accent colour. SwiftUI says so only to the row with the focus, which a row that is
    /// open from the start has not, and makes the words of all of them white.
    var isFilled = false
    /// Whether iOS makes all accents grey, and with them that ground, behind a question. To the row with the focus
    /// SwiftUI goes on saying that the ground is strong.
    var isDimmed = false
    /// How wide the arrow of a link and its distance to the row are, or 0 without one.
    var roomOfArrow: CGFloat = 0
    /// Whether the grip for moving the row is there.
    var hasGrip = false
}

extension View {
    /// Says to what is in here whether iOS fills the cell around it with the accent colour. A row does so for its parts.
    /// What has a colour of its own, such as a tag, can also stand in a cell by itself, as in a table.
    func onGround(of cell: Binding<RowCell>) -> some View { modifier(GroundOfCell(cell: cell)) }
}

private struct GroundOfCell: ViewModifier {
    @Binding var cell: RowCell
    @Environment(\.isInRow) private var isInRow

    func body(content: Content) -> some View {
        content
            .transformEnvironment(\.backgroundProminence) {
                if cell.isFilled { $0 = .increased } else if cell.isDimmed { $0 = .standard }
            }
            .background { if !isInRow { RowCellReader(cell: $cell) } }
    }
}

/// Behind a row: finds the cell of the list around it and reads what iOS did with it. Outside of a list it finds
/// nothing.
struct RowCellReader: View {
    @Binding var cell: RowCell
    @Environment(\.isInList) private var isInList
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        if isInList {
            let line = UIFont.TextStyle.body.font(at: dynamicTypeSize).lineHeight
            Reader(cell: $cell, line: line, prominence: prominence)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    private struct Reader: UIViewRepresentable {
        @Binding var cell: RowCell
        /// How high a line of the name is.
        let line: CGFloat
        /// Only so that SwiftUI calls `updateUIView` when the focus comes or goes.
        let prominence: BackgroundProminence

        func makeUIView(context: Context) -> RowCellView { RowCellView() }

        func updateUIView(_ view: RowCellView, context: Context) {
            view.last = cell
            view.line = line
            view.say = { cell = $0 }
            view.setNeedsLayout()
        }
    }
}

final class RowCellView: UIView {
    fileprivate var last = RowCell()
    fileprivate var line: CGFloat = 0
    fileprivate var say: (@MainActor (RowCell) -> Void)?
    private weak var cell: UICollectionViewCell?
    private var choosing: NSKeyValueObservation?
    private var looking: Task<Void, Never>?
    private var height: CGFloat = 0

    private var traits: (any UITraitChangeRegistration)?

    private func tellTraits(_ when: String) {
        let cell = around(UICollectionViewCell.self)
        TrialLog.say(
            "\(when), list kind \(traitCollection.listEnvironment.rawValue), in the cell "
                + "\(cell?.traitCollection.listEnvironment.rawValue ?? -1), window \(window != nil), "
                + "tint \(tintAdjustmentMode.rawValue), cell \(TrialLog.place(cell?.frame ?? .zero)), content "
                + "\(TrialLog.place(cell?.contentView.frame ?? .zero)), row \(TrialLog.place(cell.map { convert(bounds, to: $0) } ?? .zero))",
            of: "ROW \(TrialLog.name(self)) of \(TrialLog.name(cell))"
        )
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if traits == nil {
            traits = registerForTraitChanges([UITraitListEnvironment.self]) { (view: RowCellView, before: UITraitCollection) in
                TrialLog.say("TRAIT \(TrialLog.name(view)): \(before.listEnvironment.rawValue) to \(view.traitCollection.listEnvironment.rawValue)")
            }
        }
        tellTraits("window")
        setNeedsLayout()
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        tellTraits("layout")
        guard let cell = around(UICollectionViewCell.self), bounds.width > 0 else { return }
        if cell !== self.cell {
            self.cell = cell
            choosing = cell.observe(\.isSelected) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.setNeedsLayout() }
            }
        }
        // The time has made room for the grip, and the name needs one line less: while a list is edited iOS does not
        // look again by itself, and the row stayed too high: `testEditing`.
        if height > 0, abs(bounds.height - height) > 0.1, cell.configurationState.isEditing {
            TrialLog.say("INVALIDATES \(TrialLog.name(cell)) from \(height) to \(bounds.height)")
            Task { [weak cell] in cell?.invalidateIntrinsicContentSize() }
        }
        height = bounds.height
        tellMarks(of: cell)
        lookAtGround(of: cell)
        var now = last
        if cell.configurationState.isEditing {
            now.hasGrip = hasGrip(cell)
        } else {
            let found = TrialLog.isOld ? roomOfArrow(in: cell.contentView) : roomBesideMargins(in: cell.contentView)
            let room = isBesideControl(in: cell.contentView) ? 0 : found
            if abs(room - last.roomOfArrow) > 0.1 { now.roomOfArrow = room }
        }
        guard now != last else { return }
        // Not in the middle of a layout.
        Task { [weak self, now] in
            guard let self else { return }
            var room = now
            (room.isFilled, room.isDimmed) = (last.isFilled, last.isDimmed)
            tell(room)
        }
    }

    private func tell(_ now: RowCell) {
        guard now != last else { return }
        last = now
        say?(now)
    }

    /// iOS paints the cell after this view has its place, and does not say when: at once for a row that somebody taps,
    /// later for one that is open from the start, and grey for as long as a menu is open, also one that changes
    /// something. So this looks for half a second after the layout, and at a row that is chosen as long as it is.
    private func lookAtGround(of cell: UICollectionViewCell) {
        looking?.cancel()
        isLooking = true
        watch(cell)
        looking = Task { [weak self, weak cell] in
            for look in 0... {
                if look > 0 { try? await Task.sleep(for: .seconds(0.1)) }
                guard !Task.isCancelled, let self, let cell, cell.window != nil else { return }
                var now = last
                (now.isFilled, now.isDimmed) = (isFilled(cell), cell.tintAdjustmentMode == .dimmed)
                if now != last {
                    TrialLog.say("GROUND \(TrialLog.name(cell)) at look \(look): filled \(now.isFilled), dimmed \(now.isDimmed)")
                }
                tell(now)
                if look == 30 || look == 100 { TrialLog.say("STILL LOOKS \(TrialLog.name(cell)) for the \(look). time, selected \(cell.isSelected)") }
                let goesOn = TrialLog.isOld ? cell.isSelected : cell.tintAdjustmentMode == .dimmed
                guard goesOn || look < 6 else {
                    isLooking = false
                    return
                }
            }
        }
    }

    private var isLooking = false
    private var watching: Task<Void, Never>?

    /// Trial: what would be missed when nobody looks any more.
    private func watch(_ cell: UICollectionViewCell) {
        guard watching == nil else { return }
        watching = Task { [weak self, weak cell] in
            var missed = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.1))
                guard let self, let cell else { return }
                guard cell.window != nil, cell === self.cell, !isLooking else { continue }
                let now = (isFilled(cell), cell.tintAdjustmentMode == .dimmed)
                let isSame = now == (last.isFilled, last.isDimmed)
                if !isSame { missed += 1 }
                if !isSame, missed == 3 {
                    TrialLog.say("MISSED \(TrialLog.name(cell)): filled \(last.isFilled) is \(now.0), dimmed \(last.isDimmed) is \(now.1), selected \(cell.isSelected)")
                }
                if isSame, missed >= 3 { TrialLog.say("RIGHT AGAIN \(TrialLog.name(cell)) after \(missed) looks") }
                if isSame { missed = 0 }
            }
        }
    }

    private func isFilled(_ cell: UICollectionViewCell) -> Bool {
        guard let tint = cell.tintColor, let ground = cell.backgroundConfiguration else { return false }
        let colors = [tint, ground.resolvedBackgroundColor(for: tint)].map { color in
            var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
            color.resolvedColor(with: cell.traitCollection).getRed(&red, green: &green, blue: &blue, alpha: nil)
            return [red, green, blue]
        }
        return zip(colors[0], colors[1]).allSatisfy { abs($0 - $1) < 0.01 }
    }

    /// A cell keeps as much free at its end as at its start, and the arrow stands before that. A row that begins
    /// further in, such as a reply, has more free at its start, and that is no room for its words. Nor is the room of
    /// something larger: an arrow and its distance are about as wide as a line is high.
    private func roomOfArrow(in content: UIView) -> CGFloat {
        let box = convert(bounds, to: content)
        let (left, right) = (box.minX, content.bounds.width - box.maxX)
        let isMirrored = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let room = max(0, isMirrored ? left - right : right - left)
        return room < line * 1.5 ? room : 0
    }

    /// The same without what the list itself keeps free, which is not the same on both sides of an iPhone Duo.
    private func roomBesideMargins(in content: UIView) -> CGFloat {
        let box = convert(bounds, to: content)
        let (left, right) = (box.minX - content.layoutMargins.left, content.bounds.width - box.maxX - content.layoutMargins.right)
        let isMirrored = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let room = max(0, isMirrored ? left - right : right - left)
        return room < line * 1.5 ? room : 0
    }

    /// Trial: all that iOS says about what is in a cell, and what the library makes of it.
    private func tellMarks(of cell: UICollectionViewCell) {
        let content: UIView = cell.contentView
        let list: UICollectionView? = around(UICollectionView.self)
        let path: IndexPath? = list?.indexPath(for: cell)
        var canMove = "not said"
        if let list, let path, let said = list.dataSource?.collectionView?(list, canMoveItemAt: path) { canMove = "\(said)" }
        var kinds = "not a list cell"
        if let cell = cell as? UICollectionViewListCell {
            let names: [String] = cell.accessories.map { String(describing: $0.accessoryType) }
            kinds = "[" + names.joined(separator: ", ") + "]"
        }
        let order: [UIView] = cell.subviews
        let place: Int = order.firstIndex(of: content) ?? order.count
        let front: [String] = order.dropFirst(place + 1).map { "\(type(of: $0)) \(TrialLog.place($0.frame))" }
        func sides(_ insets: UIEdgeInsets?) -> String {
            guard let insets else { return "none" }
            return String(format: "%.1f/%.1f", insets.left, insets.right)
        }
        func short(_ number: CGFloat) -> String { String(format: "%.1f", number) }
        var lines: [String] = []
        lines.append("editing \(cell.configurationState.isEditing), selected \(cell.isSelected), grip \(hasGrip(cell))")
        lines.append("accessories \(kinds), can move \(canMove), in front [\(front.joined(separator: ", "))]")
        lines.append("row \(TrialLog.place(convert(bounds, to: content))) in \(TrialLog.place(content.frame))")
        lines.append("margins content \(sides(content.layoutMargins)) cell \(sides(cell.layoutMargins)) list \(sides(list?.layoutMargins))")
        lines.append("safe \(sides(list?.safeAreaInsets)) adjusted \(sides(list?.adjustedContentInset))")
        lines.append("room \(short(roomOfArrow(in: content))) without margins \(short(roomBesideMargins(in: content))) line \(short(line))")
        lines.append("control \(isBesideControl(in: content)), small inside [\(small(in: content, of: content).joined(separator: ", "))]")
        lines.append("all \(TrialLog.order(in: cell))")
        let number: String = path.map { "\($0.section).\($0.item)" } ?? "none"
        TrialLog.say(lines.joined(separator: "; "), of: "MARKS \(TrialLog.name(cell)) at \(number)")
    }

    private func small(in view: UIView, of content: UIView, depth: Int = 0) -> [String] {
        guard depth < 8 else { return [] }
        var found: [String] = []
        for part in view.subviews {
            if (3...30).contains(part.bounds.width), (3...30).contains(part.bounds.height) {
                found.append("\(type(of: part)) \(TrialLog.place(part.convert(part.bounds, to: content)))")
            }
            found += small(in: part, of: content, depth: depth + 1)
        }
        return found
    }

    /// The switch or the stepper that iOS puts beside this row stands in the middle and needs its room for every line.
    private func isBesideControl(in view: UIView) -> Bool {
        view.subviews.contains { $0 is UIControl || isBesideControl(in: $0) }
    }

    /// Something small beside the content, in the half where the row ends.
    private func hasGrip(_ cell: UICollectionViewCell) -> Bool {
        let isMirrored = effectiveUserInterfaceLayoutDirection == .rightToLeft
        return RowAccessoryView.accessories(of: cell).contains {
            ($0.center.x > cell.bounds.midX) != isMirrored
        }
    }
}
