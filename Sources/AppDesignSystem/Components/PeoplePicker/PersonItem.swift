import SwiftUI

/// One person as the library shows them, in a `PeoplePicker`, a comment or a history. Map your own model to it.
public struct PersonItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    /// Tells people with the same name apart: a team, a role, a place.
    public let subtitle: String?
    public let image: Image?
    /// A picture from the network. `image` goes first when there are both.
    public let imageURL: URL?

    public init(
        id: String,
        name: String,
        subtitle: String? = nil,
        image: Image? = nil,
        imageURL: URL? = nil
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.image = image
        self.imageURL = imageURL
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension PersonItem {
    /// For an `Avatar` beside the name, on your own page: the picture, and without one the initials.
    public var avatar: Avatar.Content { image == nil ? .url(imageURL, name: name) : .image(image, name: name) }
}

/// The row of a person to choose. The second line is as large as the name and stands right below it, as in Contacts:
/// `peoplepicker-ios-chosen`, `people-contacts`. A tap chooses, so no page behind it has the whole name, and none is
/// cut: `people-contacts-long`.
struct PersonRow: View {
    let person: PersonItem

    var body: some View {
        ItemRow(person.name) { Avatar(person.avatar).kept() } details: { secondLine }
            .wrapped()
    }

    @ViewBuilder private var secondLine: some View {
        if let subtitle = person.subtitle {
            Text(subtitle)
                .font(.body)
                // Takes back what a row keeps free above a smaller line: `peoplepicker-name-to-note`.
                .padding(.top, -RowMetrics.titleToNote)
                .spec("Text", label: subtitle, tokens: [.font(.body), .foreground(".secondary", .secondary)])
        }
    }
}
