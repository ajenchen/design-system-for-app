import SwiftUI

extension CGFloat {
    /// "A button needs a hit region of at least 44x44 pt": Human Interface Guidelines, Buttons.
    static let touchTarget: CGFloat = 44
}

extension View {
    /// Put it on a button that is a line of text or a small symbol: it can be touched on at least 44 by 44 points, and
    /// nothing around it moves. The button looks like a borderless one.
    public func touchTarget() -> some View {
        buttonStyle(TouchTargetButtonStyle())
    }

    /// The label of a button in the middle of its own touch target. Alone it takes that room from its neighbours.
    func inTouchTarget() -> some View {
        frame(minWidth: .touchTarget, minHeight: .touchTarget).contentShape(.rect)
    }

    /// For a menu that is a row by itself, with a label that takes the height it gets. The row is high enough already,
    /// but iOS opens a menu only where its label is, one line high, and a larger content shape does not change that.
    func rowTouchTarget() -> some View {
        RowTouchTarget { self }
    }
}

/// The only way from a small button to a large target. The button has to be as large as its target, because assistive
/// technologies take its frame and not its content shape, and because a touch beside the words has to show that it is
/// one. So the button is there twice: hidden, for the room that it takes, and larger above it.
struct TouchTargetButton<Alone: View, Look: View>: View {
    let configuration: PrimitiveButtonStyleConfiguration
    /// The button as iOS makes it. Its room is the room that this one takes.
    @ViewBuilder let alone: Alone
    /// What people see in the middle of the target.
    @ViewBuilder let look: Look

    var body: some View {
        alone.hidden().overlay {
            Button(role: configuration.role) {
                configuration.trigger()
            } label: {
                look.inTouchTarget()
            }
            .buttonStyle(.borderless)
        }
    }
}

private struct TouchTargetButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TouchTargetButton(configuration: configuration) {
            // A label alone would take another room, because the button gives it its font: 15 points in a
            // `ContentUnavailableView`, and not 17.
            Button {} label: { configuration.label }.buttonStyle(.borderless)
        } look: {
            configuration.label
        }
    }
}

/// Takes the room of the words, so that the row stays as high as iOS makes it, and is as high as a touch needs.
private struct RowTouchTarget: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
            proposal: ProposedViewSize(width: bounds.width, height: max(bounds.height, .touchTarget))
        )
    }
}
