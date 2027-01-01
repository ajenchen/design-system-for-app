import SwiftUI

/// Where every part of a row stands. Only `RowStack` uses it.
struct RowLayout: Layout {
    enum Arrangement {
        /// Everything in the middle of the row, as iOS does, and no more text than fits beside the picture.
        case centered
        /// The text from the top down. What is read on the first line, what is touched at the middle of the picture.
        case fromTop
        /// Everything in the middle, unless that would not look right for this text: then from the top.
        case alone
        /// The largest text sizes: from the top, and what belongs to the text comes below it.
        case stacked
    }

    let arrangement: Arrangement
    /// How far the arrow of iOS and its distance reach beyond the end of this row. The lines below it use that room.
    let roomOfArrow: CGFloat

    struct Cache {
        fileprivate var rows: [CGFloat?: RowPlaces] = [:]
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        places(proposal.width, subviews, &cache).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let row = places(bounds.width, subviews, &cache)
        for (view, place) in zip(subviews, row.places) {
            view.place(at: CGPoint(x: bounds.minX + place.x, y: bounds.minY + place.y), proposal: place.proposal)
        }
    }

    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat? {
        let row = places(bounds.width, subviews, &cache)
        switch guide {
        case .rowName: return bounds.minY + row.nameLine
        case .rowTouch: return bounds.minY + row.touchLine
        case .rowTop: return row.isFromTop ? bounds.minY : nil
        case .firstTextBaseline: return row.firstBaseline.map { bounds.minY + $0 }
        case .lastTextBaseline: return row.lastBaseline.map { bounds.minY + $0 }
        default: return nil
        }
    }

    /// The line between two rows begins at the text, as in iOS, and not at the letters in a picture.
    func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat? {
        guard guide == .listRowSeparatorLeading else { return nil }
        return bounds.minX + places(bounds.width, subviews, &cache).lineStart
    }

    private func places(_ width: CGFloat?, _ subviews: Subviews, _ cache: inout Cache) -> RowPlaces {
        if let row = cache.rows[width] { return row }
        let row = RowPlaces(arrangement, width: width, roomOfArrow: roomOfArrow, subviews: subviews)
        cache.rows[width] = row
        return row
    }
}

private struct RowPlaces {
    struct Place {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var proposal = ProposedViewSize.unspecified
    }

    private(set) var places: [Place]
    private(set) var size = CGSize.zero
    private(set) var isFromTop = true
    private(set) var nameLine: CGFloat = 0
    private(set) var touchLine: CGFloat = 0
    private(set) var textStart: CGFloat = 0
    private(set) var firstBaseline: CGFloat?
    private(set) var lastBaseline: CGFloat?

    private let subviews: LayoutSubviews
    private let pictures: [Int]
    private let name: Int?
    private var notes: [Int]
    /// What stands on the line of the name, from left to right.
    private var line: [Int]
    /// What has a column of its own.
    private var controls: [Int]

    init(_ arrangement: RowLayout.Arrangement, width: CGFloat?, roomOfArrow: CGFloat, subviews: LayoutSubviews) {
        self.subviews = subviews
        places = subviews.map { _ in Place() }
        let parts = subviews.map { $0[RowPartKey.self] }
        name = parts.firstIndex { $0 == .name || $0 == .content }
        // What a row does not have, such as a note, can be here as something empty. It takes no place and no distance.
        // A field with several lines has no size of its own either, only one for a width.
        func isEmpty(_ index: Int) -> Bool {
            subviews[index].sizeThatFits(.unspecified) == .zero
                && subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)) == .zero
        }
        func all(_ wanted: RowPart...) -> [Int] {
            parts.indices.filter { wanted.contains(parts[$0]) && !isEmpty($0) }
        }
        pictures = all(.picture)
        notes = all(.note)
        line = all(.supplement, .tag, .value, .checkmark)
        controls = all(.control, .toggle)
        if arrangement != .stacked { moveWideTagBelow(in: width) }
        switch arrangement {
        case .centered:
            center(in: width, isCut: true)
            // As the row in it does.
            if hasRowFromTop { beginAtTop(in: width, roomOfArrow: roomOfArrow) }
        case .fromTop: beginAtTop(in: width, roomOfArrow: roomOfArrow)
        case .alone:
            center(in: width, isCut: false)
            if !looksRightCentered { beginAtTop(in: width, roomOfArrow: roomOfArrow) }
        case .stacked: beginAtTop(in: width, roomOfArrow: roomOfArrow, isStacked: true)
        }
    }
}

// MARK: A tag without room

private extension RowPlaces {
    /// The name goes on in the next line, and the tag stays at the end of the first. Only when the name would get less
    /// than half of the width, the tag stands below it, as the value of a `LabeledContent` that does not fit.
    mutating func moveWideTagBelow(in width: CGFloat?) {
        guard let width, let name,
              let tag = line.first(where: { subviews[$0][RowPartKey.self] == .tag }) else { return }
        let own = subviews.map { $0.sizeThatFits(.unspecified).width }
        let picture = placePictures().width
        let column = width - picture - controls.map { own[$0] }.reduce(0, +) - gaps(before: controls)
        let room = column - line.map { own[$0] }.reduce(0, +) - gaps(before: line)
        guard room < min(own[name], column / 2) else { return }
        line.removeAll { $0 == tag }
        notes.insert(tag, at: 0)
    }
}

// MARK: In the middle

private extension RowPlaces {
    mutating func center(in width: CGFloat?, isCut: Bool) {
        let picture = placePictures()
        textStart = picture.width
        let end = line + controls
        let widths = share(of: end, in: width.map { $0 - textStart })
        let column = width.map { max(0, $0 - textStart - widths.reduce(0, +) - gaps(before: end)) }

        // One line of the name and one of the note, or two of the name when it stands alone, or as many as the picture
        // has room for.
        var heights: [Int: CGFloat] = [:]
        if isCut, let name, subviews[name][RowPartKey.self] == .name {
            let one = firstLine(of: name)
            let room = picture.height + Limit.sameHeight
            let isOne = !notes.isEmpty || hasSupplement
            heights[name] = isOne ? 0 : max(room, one * Limit.twoLines)
            // A tag that found no room beside the name is read to its end, as the value of a `LabeledContent` there.
            let tags = notes.filter { subviews[$0][RowPartKey.self] == .tag }
            let least = notes.map { note in
                guard tags.contains(note) else { return firstLine(of: note) }
                return subviews[note].sizeThatFits(ProposedViewSize(width: column, height: nil)).height
            }
            var left = room - one - least.map { $0 + RowMetrics.titleToNote }.reduce(0, +)
            for note in notes where !tags.contains(note) {
                let line = firstLine(of: note)
                let proposal = ProposedViewSize(width: column, height: max(0, left) + line)
                heights[note] = proposal.height
                left += line - subviews[note].sizeThatFits(proposal).height
            }
        }
        let texts = allTexts.map { ($0, ProposedViewSize(width: column, height: heights[$0])) }
        let sizes = texts.map { subviews[$0.0].sizeThatFits($0.1) }
        let textHeight = Self.height(ofTexts: sizes.map(\.height))
        let controlHeight = controls.filter { subviews[$0][RowPartKey.self] == .control }
            .map { subviews[$0].sizeThatFits(.unspecified).height }.max() ?? 0
        let height = max(picture.height, textHeight, controlHeight)

        for index in pictures { places[index].y += (height - picture.height) / 2 }
        var y = (height - textHeight) / 2
        for (text, size) in zip(texts, sizes) {
            places[text.0] = Place(x: textStart, y: y, proposal: text.1)
            y += size.height + RowMetrics.titleToNote
        }
        let start = textStart + (column ?? sizes.map(\.width).max() ?? 0)
        var x = start
        for (index, own) in zip(end, widths) {
            x += gap(before: index)
            let proposal = ProposedViewSize(width: own, height: nil)
            let y = (height - subviews[index].sizeThatFits(proposal).height) / 2
            places[index] = Place(x: x, y: y, proposal: proposal)
            x += own
        }
        size = CGSize(width: width ?? x, height: height)
        isFromTop = false
        nameLine = height / 2
        touchLine = height / 2
        readBaselines()
    }

    var hasRowFromTop: Bool {
        name.map { subviews[$0].dimensions(in: places[$0].proposal)[explicit: .rowTop] != nil } ?? false
    }

    /// Not when the text is higher than the picture and more than two lines, and not when a supplement stands beside the
    /// name and there is more than one line of text.
    var looksRightCentered: Bool {
        guard let name else { return true }
        if hasRowFromTop { return false }
        let one = firstLine(of: name)
        let height = Self.height(ofTexts: allTexts.map { subviews[$0].sizeThatFits(places[$0].proposal).height })
        if hasSupplement { return height < one * Limit.symbol }
        let picture = pictures.map { subviews[$0].sizeThatFits(.unspecified).height }.max() ?? 0
        return height <= max(one * Limit.twoLines, picture + Limit.sameHeight)
    }
}

// MARK: From the top

private extension RowPlaces {
    /// - Parameter isStacked: Beside the largest text stand only the picture, as in Settings, a checkmark and a switch.
    ///   What is read comes right below the name, as in Messages, and what is touched below everything.
    mutating func beginAtTop(in width: CGFloat?, roomOfArrow: CGFloat, isStacked: Bool = false) {
        isFromTop = true
        let picture = placePictures()
        textStart = picture.width
        var (read, touched) = ([Int](), [Int]())
        if isStacked {
            read = line.filter { subviews[$0][RowPartKey.self] != .checkmark }
            touched = controls.filter { subviews[$0][RowPartKey.self] != .toggle }
            line.removeAll { read.contains($0) }
            controls.removeAll { touched.contains($0) }
        } else {
            moveLowControlsToLine()
        }
        let columns = share(of: controls, in: width.map { $0 - textStart })
        let column = width.map { max(0, $0 - textStart - columns.reduce(0, +) - gaps(before: controls)) }
        // A picture at the first line can be higher than one line of the largest text.
        let top = isStacked && hasSmallPicture ? max(0, (picture.height - (name.map(firstLine) ?? 0)) / 2) : 0
        let text = placeTexts(in: column, from: top, below: read, roomOfArrow: controls.isEmpty ? roomOfArrow : 0)
        touchLine = pictures.isEmpty || hasSmallPicture ? touchLineOfContent : picture.height / 2
        if hasSmallPicture { for index in pictures { places[index].y += touchLine - picture.height / 2 } }

        var x = textStart + (column ?? text.width)
        var height = max(picture.height, top + text.height)
        for (index, own) in zip(controls, columns) {
            x += gap(before: index)
            height = max(height, placeControl(index, x: x, width: own))
            x += own
        }
        var before = notes.last ?? read.last ?? name
        for index in touched {
            let distance = before.map { subviews[$0].spacing.distance(to: subviews[index].spacing, along: .vertical) }
            let proposal = ProposedViewSize(width: column, height: nil)
            places[index] = Place(x: textStart, y: height + (distance ?? 0), proposal: proposal)
            height = places[index].y + subviews[index].sizeThatFits(proposal).height
            before = index
        }
        size = CGSize(width: width ?? x, height: height)
        readBaselines()
    }

    /// The name with what stands on its line, and then everything below it. Answers how wide and high all of it is.
    private mutating func placeTexts(
        in column: CGFloat?, from top: CGFloat = 0, below: [Int] = [], roomOfArrow: CGFloat
    ) -> CGSize {
        var below = below + notes
        guard let name else { return .zero }
        // A value that does not fit beside the name goes below it, as in iOS.
        if let column, let value = line.first(where: { subviews[$0][RowPartKey.self] == .value }) {
            let both = [name, value].map { subviews[$0].sizeThatFits(.unspecified).width }.reduce(0, +)
            if both + gaps(before: line) > column {
                line.removeAll { $0 == value }
                below.insert(value, at: 0)
            }
        }
        let widths = share(of: line, in: column)
        let proposal = ProposedViewSize(
            width: column.map { max(0, $0 - widths.reduce(0, +) - gaps(before: line)) }, height: nil
        )
        let first = subviews[name].dimensions(in: proposal)
        places[name] = Place(x: textStart, y: top, proposal: proposal)
        nameLine = top + (first[explicit: .rowName]
            ?? (first[.firstTextBaseline] + first.height - first[.lastTextBaseline]) / 2)
        var x = proposal.width ?? first.width
        for (index, own) in zip(line, widths) {
            x += gap(before: index)
            let proposal = ProposedViewSize(width: own, height: nil)
            let view = subviews[index].dimensions(in: proposal)
            // Texts beside each other stand on one baseline, a small button at the middle of the line.
            let isText = subviews[index][RowPartKey.self] != .control
            let y = isText ? top + first[.firstTextBaseline] - view[.firstTextBaseline] : nameLine - view.height / 2
            places[index] = Place(x: textStart + x, y: y, proposal: proposal)
            x += own
        }
        var y = top + first.height
        for index in below {
            let isNote = subviews[index][RowPartKey.self] == .note
            let proposal = ProposedViewSize(width: column.map { $0 + (isNote ? roomOfArrow : 0) }, height: nil)
            places[index] = Place(x: textStart, y: y + RowMetrics.titleToNote, proposal: proposal)
            let own = subviews[index].sizeThatFits(proposal)
            y = places[index].y + own.height
            x = max(x, own.width)
        }
        return CGSize(width: x, height: y - top)
    }

    /// A small button beside a time stands in the same line, a higher one does not.
    private mutating func moveLowControlsToLine() {
        guard let name, !line.isEmpty else { return }
        let low = controls.filter {
            subviews[$0][RowPartKey.self] == .control
                && subviews[$0].sizeThatFits(.unspecified).height < Limit.control * firstLine(of: name)
        }
        line += low
        controls.removeAll { low.contains($0) }
    }

    /// At the line of what is touched. Answers how far down it reaches.
    private mutating func placeControl(_ index: Int, x: CGFloat, width: CGFloat) -> CGFloat {
        let proposal = ProposedViewSize(width: width, height: nil)
        let height = subviews[index].sizeThatFits(proposal).height
        places[index] = Place(x: x, y: touchLine - height / 2, proposal: proposal)
        return subviews[index][RowPartKey.self] == .toggle ? 0 : touchLine + height / 2
    }

    /// Where the line to the next row begins: at the text, also when that is in a row that this one holds.
    var lineStart: CGFloat {
        guard let name, subviews[name][RowPartKey.self] == .content else { return textStart }
        let place = places[name]
        let own = subviews[name].dimensions(in: place.proposal)[explicit: .listRowSeparatorLeading]
        return own.map { place.x + $0 } ?? textStart
    }

    /// Without a picture of its own a row can hold a row that has one.
    private var touchLineOfContent: CGFloat {
        guard let name else { return nameLine }
        let place = places[name]
        return subviews[name].dimensions(in: place.proposal)[explicit: .rowTouch].map { place.y + $0 } ?? nameLine
    }
}

// MARK: Both

/// Which kind of thing something is, by its height in lines of the name. Nobody sees these as a distance: each lies
/// between two kinds that iOS draws, a symbol of 1.1 and a picture of 2.2 lines, a time of 0.9 and a small button of
/// 1.4, two lines and three.
private enum Limit {
    static let symbol: CGFloat = 1.5
    static let control: CGFloat = 1.2
    static let twoLines: CGFloat = 2.5
    /// In points: three lines are 60.3 beside a picture of 60, and still as high as it.
    static let sameHeight: CGFloat = 1
}

private extension RowPlaces {

    /// One below the other.
    static func height(ofTexts heights: [CGFloat]) -> CGFloat {
        let gaps = CGFloat(max(0, heights.count - 1)) * RowMetrics.titleToNote
        return heights.reduce(gaps, +)
    }

    var allTexts: [Int] { (name.map { [$0] } ?? []) + notes }

    var hasSupplement: Bool { line.contains { [.supplement, .tag].contains(subviews[$0][RowPartKey.self]) } }

    /// About as high as one line, such as a symbol: it stands beside the first line at every size of the text.
    var hasSmallPicture: Bool {
        guard let name, !pictures.isEmpty else { return false }
        let text = subviews[name].dimensions(in: ProposedViewSize(width: nil, height: 0))
        let line = text.height - text[.lastTextBaseline] + text[.firstTextBaseline]
        return pictures.allSatisfy { subviews[$0].sizeThatFits(.unspecified).height < Limit.symbol * line }
    }

    func firstLine(of index: Int) -> CGFloat {
        subviews[index].sizeThatFits(ProposedViewSize(width: nil, height: 0)).height
    }

    /// Beside each other and at the middle of the highest. Answers how high they are, and how far the text is away.
    mutating func placePictures() -> CGSize {
        let sizes = pictures.map { subviews[$0].sizeThatFits(.unspecified) }
        let height = sizes.map(\.height).max() ?? 0
        var x: CGFloat = 0
        for (position, index) in pictures.enumerated() {
            if position > 0 {
                let before = subviews[pictures[position - 1]].spacing
                x += before.distance(to: subviews[index].spacing, along: .horizontal)
            }
            places[index] = Place(x: x, y: (height - sizes[position].height) / 2)
            x += sizes[position].width
        }
        return CGSize(width: pictures.isEmpty ? 0 : x + RowMetrics.pictureToText, height: height)
    }

    /// As wide as they like, but the text keeps room for at least a letter.
    func share(of end: [Int], in width: CGFloat?) -> [CGFloat] {
        func ownWidth(of index: Int, in room: CGFloat?) -> CGFloat {
            subviews[index].sizeThatFits(ProposedViewSize(width: room, height: nil)).width
        }
        let shortest = allTexts.map { ownWidth(of: $0, in: 0) }.max() ?? 0
        var left = width.map { $0 - shortest - gaps(before: end) }
        return end.map { index in
            var own = ownWidth(of: index, in: nil)
            if let room = left {
                if own > room { own = ownWidth(of: index, in: max(0, room)) }
                left = room - own
            }
            return own
        }
    }

    func gaps(before end: [Int]) -> CGFloat { end.map(gap).reduce(0, +) }

    /// The distance of iOS between this and what stands before it at the end of the row.
    func gap(before index: Int) -> CGFloat {
        // A time and a tag are read beside the name as a value is. By itself iOS leaves nothing between a text and a tag.
        if [.value, .supplement, .tag].contains(subviews[index][RowPartKey.self]) { return RowMetrics.nameToValue }
        let end = line + controls
        let before = end.firstIndex(of: index).flatMap { $0 > 0 ? end[$0 - 1] : nil } ?? name
        guard let before else { return 0 }
        // A row in this one may have empty parts, such as a note that is not there. They ask for no distance at all.
        let own = subviews[before][RowPartKey.self] == .content ? ViewSpacing() : subviews[before].spacing
        return own.distance(to: subviews[index].spacing, along: .horizontal)
    }

    mutating func readBaselines() {
        func baseline(_ guide: VerticalAlignment, of index: Int) -> CGFloat {
            places[index].y + subviews[index].dimensions(in: places[index].proposal)[guide]
        }
        firstBaseline = allTexts.first.map { baseline(.firstTextBaseline, of: $0) }
        lastBaseline = allTexts.last.map { baseline(.lastTextBaseline, of: $0) }
    }
}
