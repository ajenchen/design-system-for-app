import SpecRecorder
import SwiftUI

/// Where the parts of a comment stand: the picture first, then who and when, then what. Rules: Comment.spec.md.
struct AuthoredRow<Trailing: View, Content: View>: View {
    let picture: Avatar.Content
    let name: String
    /// The time, at the end of the first line.
    let details: String
    /// Its words are being changed. The × takes the place of the picture; who and when are as pale as everything else.
    var isEdited = false
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        RowStack(.fromTop) {
            // As in the list of Messages, large words have the whole width.
            if !dynamicTypeSize.isAccessibilitySize {
                if isEdited {
                    EmptyPicture().threadColumn().rowPart(.picture)
                } else {
                    Avatar(picture).threadPicture().rowPart(.picture)
                }
            }
            Text(name)
                .font(.headline)
                .accessibilityLabel(details.isEmpty ? name : "\(name)，\(details)")
                // People who use VoiceOver can jump from one entry to the next with the rotor.
                .accessibilityAddTraits(.isHeader)
                .spec("Text", label: name, tokens: [.font(.headline), .foreground("Color(.label)", Color(.label))])
                .pale(isEdited)
                .rowPart(.name)
            if !details.isEmpty {
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(RowStyle.value)
                    .accessibilityHidden(true)
                    .spec(
                        "Text",
                        label: details,
                        tokens: [
                            .font(.subheadline), .foreground("Color(.secondaryLabel)", Color(.secondaryLabel)),
                        ]
                    )
                    .pale(isEdited)
                    .rowPart(.supplement)
            }
            trailing.rowPart(.control)
            content.rowPart(.note)
        }
        .withThreadLine(isPale: isEdited)
    }
}

/// The room of the picture, without the picture.
struct EmptyPicture: View {
    @ScaledMetric(relativeTo: .body) private var diameter = Avatar.Size.row.diameter

    var body: some View {
        let side = min(diameter, Avatar.Size.row.largestDiameter)
        Color.clear.frame(width: side, height: side)
    }
}
