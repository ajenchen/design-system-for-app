import SwiftUI
import UIKit

extension View {
    /// What iOS draws beside a row of a list, which is the circle for choosing, the minus for deleting and the grip for
    /// moving, stands at this height of the row and not in the middle of it. A `RowStack` does this itself.
    func rowAccessories(at guide: VerticalAlignment?) -> some View {
        overlay(alignment: Alignment(horizontal: .leading, vertical: guide ?? .center)) {
            if guide != nil { RowAccessoryPoint() }
        }
    }
}

private struct RowAccessoryPoint: View {
    @Environment(\.isInList) private var isInList
    @Environment(\.editMode) private var editMode
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        if isInList {
            // As wide as the row: it becomes narrower when the circles come in, and that is when they have to move.
            RowAccessoryMover(isEditing: editMode?.wrappedValue.isEditing == true, prominence: prominence)
                // Nobody sees it. It only says how high: `testMarksStayWhenARowIsMoved`.
                .frame(height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct RowAccessoryMover: UIViewRepresentable {
    /// Only so that SwiftUI calls `updateUIView` when they change: the row is edited, the row is chosen.
    let isEditing: Bool
    let prominence: BackgroundProminence

    func makeUIView(context: Context) -> RowAccessoryView { RowAccessoryView() }

    func updateUIView(_ view: RowAccessoryView, context: Context) { view.follow() }
}

/// Finds the cell of the list around it and keeps what iOS put beside the content of that cell at its own height. It
/// uses only `subviews`, sizes and positions. When it finds nothing, everything stays where iOS puts it.
final class RowAccessoryView: UIView {
    /// All in each cell: a row in a row has one too, and when a row is drawn anew the old one is there a little longer.
    private static let all = NSMapTable<UICollectionViewCell, NSHashTable<RowAccessoryView>>.weakToStrongObjects()

    private static var count = 0
    private let number: Int
    private weak var cell: UICollectionViewCell?
    private var observations: [ObjectIdentifier: NSKeyValueObservation] = [:]
    private var clock: CADisplayLink?
    private var ticks = 0
    private var isPlacing = false

    init() {
        Self.count += 1
        number = Self.count
        super.init(frame: .zero)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Only from code") }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil { letGo() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        cell = around(UICollectionViewCell.self)
        if let cell {
            let others = Self.all.object(forKey: cell) ?? .weakObjects()
            others.add(self)
            Self.all.setObject(others, forKey: cell)
        }
        follow()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        follow()
    }

    /// Now, and in every frame until a second after the list was edited: iOS adds the circles a little later, and puts
    /// them into the middle again when a row has been moved or the phone turned.
    func follow() {
        guard let cell, bounds.width > 0 else { return }
        let all = Self.all.object(forKey: cell)?.allObjects ?? []
        guard Self.first(of: all) === self else { return stop() }
        for other in all where other !== self { other.stop() }
        if TrialLog.isOld { place() }
        // A list that nobody has edited has nothing beside its rows.
        guard cell.configurationState.isEditing || !observations.isEmpty else { return }
        if !TrialLog.isOld { place() }
        ticks = 60
        guard clock == nil else { return }
        let clock = CADisplayLink(target: self, selector: #selector(tick))
        clock.add(to: .main, forMode: .common)
        self.clock = clock
    }

    @objc private func tick() {
        place()
        ticks = cell?.configurationState.isEditing == true ? 60 : ticks - 1
        if ticks <= 0 {
            guard TrialLog.isOld else { return stop() }
            clock?.invalidate()
            clock = nil
        }
    }

    private func place() {
        guard let cell, window != nil, !isPlacing else { return }
        isPlacing = true
        defer { isPlacing = false }
        let head = convert(CGPoint(x: bounds.midX, y: bounds.midY), to: cell).y
        for view in Self.accessories(of: cell) {
            let id = ObjectIdentifier(view)
            let isNew = observations[id] == nil
            // What is there before or after the editing is no mark of it.
            if isNew, !TrialLog.isOld, !cell.configurationState.isEditing { continue }
            if abs(view.center.y - head) > 0.1 {
                TrialLog.say(
                    "MOVES \(type(of: view)) number \(cell.subviews.firstIndex(of: view) ?? -1), content is number "
                        + "\(cell.subviews.firstIndex(of: cell.contentView) ?? -1), size \(view.bounds.size), middle "
                        + "\(view.center.y) to \(head), editing \(cell.configurationState.isEditing), new \(isNew), "
                        + "selected \(cell.isSelected), cell \(TrialLog.place(cell.frame))"
                )
                // A new one is on its way in from the side. It does not come down from the middle as well.
                if isNew { UIView.performWithoutAnimation { view.center.y = head } } else { view.center.y = head }
            }
            if isNew {
                // When iOS lays the cell out again, it moves them back. Answered at once and so in the same animation:
                // nothing slides. Then once more in the next frames: in a cell that grew, the row itself moves later.
                observations[id] = view.layer.observe(\.position) { [weak self] _, _ in
                    MainActor.assumeIsolated {
                        guard let self, !self.isPlacing else { return }
                        self.follow()
                    }
                }
            }
        }
    }

    private func stop() {
        clock?.invalidate()
        clock = nil
        observations = [:]
    }

    /// The next row in this cell may have another head, or none.
    private func letGo() {
        stop()
        guard let cell else { return }
        self.cell = nil
        let others = Self.all.object(forKey: cell)
        others?.remove(self)
        cell.setNeedsLayout()
        Self.first(of: others?.allObjects ?? [])?.follow()
    }

    /// The outer row counts, and of two alike the new one.
    private static func first(of views: [RowAccessoryView]) -> RowAccessoryView? {
        views.max { ($0.bounds.width, $0.number) < ($1.bounds.width, $1.number) }
    }

    /// What stands beside the content: small, and neither the content nor a line nor the ground, which iOS puts behind the
    /// content. A new ground is small at first, and one that was taken for a circle stood too high.
    static func accessories(of cell: UICollectionViewCell) -> [UIView] {
        if cell.configurationState.isEditing { TrialLog.say(TrialLog.order(in: cell), of: "EDITED \(TrialLog.name(cell))") }
        guard !TrialLog.isOld else { return oldAccessories(of: cell) }
        let content = cell.subviews.firstIndex(of: cell.contentView).map { $0 + 1 } ?? 0
        return cell.subviews.dropFirst(content).filter { (4...80).contains($0.bounds.width) && $0.bounds.height > 8 }
    }

    private static func oldAccessories(of cell: UICollectionViewCell) -> [UIView] {
        cell.subviews.filter {
            $0 !== cell.contentView && $0 !== cell.backgroundView && $0 !== cell.selectedBackgroundView
                && (4...80).contains($0.bounds.width) && $0.bounds.height > 8
        }
    }
}
