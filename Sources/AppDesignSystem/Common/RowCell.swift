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
        lookAtGround(of: cell)
        var now = last
        if cell.configurationState.isEditing {
            now.hasGrip = hasGrip(cell)
        } else {
            let room = isBesideControl(in: cell.contentView) ? 0 : roomOfArrow(in: cell.contentView)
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
        looking = Task { [weak self, weak cell] in
            for look in 0... {
                if look > 0 { try? await Task.sleep(for: .seconds(0.1)) }
                guard !Task.isCancelled, let self, let cell, cell.window != nil else { return }
                var now = last
                (now.isFilled, now.isDimmed) = (isFilled(cell), cell.tintAdjustmentMode == .dimmed)
                tell(now)
                guard cell.isSelected || look < 6 else { return }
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
