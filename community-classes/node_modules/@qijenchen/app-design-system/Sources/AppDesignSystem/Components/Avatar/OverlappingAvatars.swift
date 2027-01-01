import SwiftUI

/// Whose something is, at the end of a row: several people lie over each other, as those who chose something in a poll
/// of Messages. Rules: Avatar.spec.md, 「好幾個人」.
struct OverlappingAvatars: View {
    private let shown: [Avatar]
    private let spoken: String

    @ScaledMetric(relativeTo: .body) private var diameter = Avatar.Size.inline.diameter

    /// Three people, and of a fourth the edge looks out before them.
    init(_ people: [Avatar]) {
        shown = Array(people.dropFirst(3).prefix(1)) + Array(people.prefix(3))
        spoken = people.spoken
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(shown.indices, id: \.self) { index in
                if index == shown.count - 1 {
                    shown[index]
                } else {
                    let step = diameter * (index == shown.count - 4 ? 9 : 31) / 48
                    shown[index]
                        .clipShape(BehindTheNext(step: step, gap: diameter * 4 / 48))
                        .padding(.trailing, step - diameter)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

@MainActor extension [Avatar] {
    /// What a row writes where it has no room for the pictures.
    var written: String { map { $0.words.written }.formatted(.list(type: .and, width: .narrow)) }
    var spoken: String { map { $0.words.spoken }.formatted(.list(type: .and, width: .narrow)) }
}

/// What the next circle leaves of this one. Between them is a gap, so that whatever ground the row has shows there.
private struct BehindTheNext: Shape {
    let step: CGFloat
    let gap: CGFloat

    func path(in rect: CGRect) -> Path {
        let next = rect.offsetBy(dx: step, dy: 0).insetBy(dx: -gap, dy: -gap)
        return Path(ellipseIn: rect).subtracting(Path(ellipseIn: next))
    }
}
