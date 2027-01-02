import SpecRecorder
import SwiftUI

/// One attached photo or video in its own proportions. Only several in one comment are squares.
/// Rules: Attachment.spec.md.
public struct AttachmentThumbnail<Content: View>: View {
    private let name: String
    private let status: AttachmentStatus
    private let open: (() -> Void)?
    private let remove: (() -> Void)?
    private let content: Content

    @Environment(\.photoPlace) private var place
    @State private var photoHasFailed = false

    /// - Parameters:
    ///   - name: What VoiceOver says: what the photo shows, or else the name of the file.
    ///   - open: Shows the photo, usually with `quickLookPreview`, also while it uploads.
    ///   - remove: Takes the photo away again. While it uploads, the same button stops the upload.
    ///   - content: The picture, `scaledToFill`. One that does not know its proportions yet needs `aspectRatio`.
    public init(
        _ name: String,
        status: AttachmentStatus = .ready,
        open: (() -> Void)? = nil,
        remove: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.name = name
        self.status = status
        self.open = open
        self.remove = remove
        self.content = content()
    }

    public var body: some View {
        BelowPhoto {
            photoWithButtons
            if let reason = status.failure {
                // Below a picture Files writes such a line in this size: `files-folders`. The photo says it already.
                Text(reason)
                    .font(.caption)
                    .foregroundStyle(ColorToken.errorText.color)
                    .multilineTextAlignment(.center)
                    .accessibilityHidden(true)
                    .spec(
                        "Text", label: reason, tokens: [.font(.caption), .foreground(NamedColor(.errorText))]
                    )
            }
        }
        .announcesFailure(status.failure.map { word("\(name)，\($0)", in: "Attachment") })
        .spec(
            "AttachmentThumbnail",
            label: name,
            usage: "AttachmentThumbnail(\"\(name)\") { preview = photo.url } content: { … }"
        )
    }

    private var photoWithButtons: some View {
        Group {
            // It is on this phone, however far it is on its way. One that can be sent again does that with a tap.
            if let open, retry == nil {
                // "A button style that doesn’t style or decorate its content": the photo keeps its colours.
                Button(action: open) { photo }.buttonStyle(.plain)
            } else {
                photo.accessibilityElement().accessibilityAddTraits(.isImage)
            }
        }
        .accessibilityLabel(name)
        .accessibilityValue(spokenStatus)
        .overlay { sendAgain }
        .overlay(alignment: .topTrailing) {
            if let remove {
                RemovePhotoButton(
                    name: name, isUploading: status.isUploading, isOnCorner: place == .page, action: remove
                )
                .padding(place.toRemoveButton)
            }
        }
    }

    private var photo: some View {
        Group {
            switch place {
            case .field:
                // As high as in the field of Messages: `photo-messages-field`.
                content.frame(height: .photoInField)
            case .aloneInComment:
                WithinSquare(side: .photoInComment) { content }
            case .page:
                OfOneWidth(width: .photoOnPage, lowest: .lowestPhotoOnPage) { content }
            case .comment:
                Color(.tertiarySystemFill).aspectRatio(1, contentMode: .fit).overlay { content }
            }
        }
        .photoInButton()
        .onPreferenceChange(PhotoHasFailed.self) { [$photoHasFailed] in $photoHasFailed.wrappedValue = $0 }
        .overlay { progress }
        .clipShape(.rect(cornerRadius: place.corner))
        .contentShape(.rect)
    }

    private var spokenStatus: String {
        switch status {
        case .ready: photoHasFailed ? word("無法載入照片", in: "Photo") : ""
        case .uploading(nil): word("等待中⋯", in: "Attachment")
        case .uploading: (status.progress ?? 0).formatted(.percent.precision(.fractionLength(0)))
        case .failed: status.failure ?? ""
        }
    }

    @ViewBuilder
    private var progress: some View {
        if status.isUploading {
            Group {
                if let value = status.progress { ring(value, Color.accentColor) } else { ProgressView() }
            }
            .onPhoto()
        }
    }

    /// The ring of iOS that fills: a round `ProgressView` only turns, `progress-round-ios`. Photos has such a ring
    /// while photos are on their way, blue, and grey when that has stopped.
    private func ring(_ value: Double, _ colour: Color) -> some View {
        Gauge(value: value) {}
            .gaugeStyle(.accessoryCircularCapacity)
            // https://support.apple.com/zh-tw/guide/iphone/iph961b96c4d/ios
            .tint(colour)
    }

    private var retry: (@MainActor () async -> Void)? {
        if case .failed(_, _, let retry) = status { retry } else { nil }
    }

    @ViewBuilder
    private var sendAgain: some View {
        if let retry {
            SendAgainButton(name: name, send: retry, fillsItsPlace: true)
                .buttonStyle(.borderless)
                .background {
                    if let value = status.progress { ring(value, Color(.systemGray)).accessibilityHidden(true) }
                }
                .onPhoto()
                .clipShape(.rect(cornerRadius: place.corner))
        }
    }
}

/// A photo and the words below it, which are never wider than the photo, also where the photo decides how wide it is.
struct BelowPhoto: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = sizes(proposal.width, subviews)
        return CGSize(
            width: sizes.first?.width ?? 0,
            height: sizes.map(\.height).reduce(gap(subviews), +)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(proposal.width, subviews)
        for (index, view) in subviews.enumerated() {
            view.place(
                at: CGPoint(x: bounds.midX, y: index == 0 ? bounds.minY : bounds.maxY),
                anchor: index == 0 ? .top : .bottom,
                proposal: ProposedViewSize(sizes[index])
            )
        }
    }

    private func sizes(_ width: CGFloat?, _ subviews: Subviews) -> [CGSize] {
        guard let photo = subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)) else { return [] }
        let below = ProposedViewSize(width: photo.width, height: nil)
        return [photo] + subviews.dropFirst().map { $0.sizeThatFits(below) }
    }

    /// iOS decides.
    private func gap(_ subviews: Subviews) -> CGFloat {
        subviews.count < 2 ? 0 : subviews[0].spacing.distance(to: subviews[1].spacing, along: .vertical)
    }
}

/// What is in it keeps its proportions, as large as the square allows, and nothing is left over around it.
struct WithinSquare: Layout {
    let side: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let side = min(proposal.width ?? side, side)
        guard let photo = subviews.first else { return .zero }
        let upright = photo.sizeThatFits(ProposedViewSize(width: nil, height: side))
        return upright.width <= side ? upright : photo.sizeThatFits(ProposedViewSize(width: side, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// What is in it is always this wide, and as high as its proportions make it. Too wide ones are cut off at the sides.
struct OfOneWidth: Layout {
    let width: CGFloat
    let lowest: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let own = subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)).height ?? 0
        return CGSize(width: width, height: max(own, lowest))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(bounds.size)
        )
    }
}

/// Photos next to each other, and in the next line what does not fit.
struct PhotosInLines: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let places = places(proposal.width, subviews)
        let right = places.map(\.maxX).max() ?? 0
        let given = proposal.width ?? right
        return CGSize(width: given.isFinite ? given : right, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, place) in zip(subviews, places(bounds.width, subviews)) {
            view.place(
                at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY),
                proposal: ProposedViewSize(place.size)
            )
        }
    }

    private func places(_ width: CGFloat?, _ subviews: Subviews) -> [CGRect] {
        var places: [CGRect] = []
        var next = CGPoint.zero
        var bottom: CGFloat = 0
        let gap = CGFloat.betweenPhotos
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            // The × of the last one in a line needs room as well.
            let end = next.x + size.width + CGFloat.removeButtonBeyondPhoto
            if next.x > 0, let width, end > width { next = CGPoint(x: 0, y: bottom + gap) }
            places.append(CGRect(origin: next, size: size))
            bottom = max(bottom, next.y + size.height)
            next.x += size.width + gap
        }
        return places
    }
}

/// Photos next to each other. In a `List` or a `Form` give it a `Section` of its own, below the one with the row that
/// adds photos, with `.listSectionSpacing(.photos)`: they stand on the page, without a card. Without photos leave the
/// section out, because a row is never lower than iOS wants. Works in a `ScrollView` too. In a `Comment` several photos
/// are squares, as many as fit the width, and a single one keeps its proportions.
///
/// Put `quickLookPreview` on the list or on the photos: behind it the list does not see that there is no card.
public struct AttachmentGrid<Content: View>: View {
    private let content: Content

    @Environment(\.photoPlace) private var place

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        if place == .comment {
            Group(subviews: content) { photos in
                // An empty grid would still push the words down.
                if photos.count == 1 {
                    content.environment(\.photoPlace, .aloneInComment)
                } else if !photos.isEmpty {
                    squares
                }
            }
            .spec("AttachmentGrid", usage: usage)
        } else {
            PhotosInLines { content }
                .spec("AttachmentGrid", usage: usage)
                // They begin where the cards begin, as in a report of TestFlight:
                // https://apps.apple.com/tw/app/id899247664
                .listRowInsets(.horizontal, 0)
                // And they have no card there: https://apps.apple.com/tw/app/id899247664
                .listRowBackground(Color.clear)
        }
    }

    private var squares: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: .attachedPhoto), alignment: .top)]) { content }
    }

    private var usage: String { "AttachmentGrid { ForEach(photos) { AttachmentThumbnail(…) } }" }
}

public extension ListSectionSpacing {
    /// From the row that adds photos to the section with the photos. iOS adds 15 above a row of its own: 30 from the
    /// row to the photo, as in a report of TestFlight: https://apps.apple.com/tw/app/id899247664
    static var photos: Self { .custom(15) }
}

private extension View {
    /// How far a photo is, or that it failed, in the middle of it.
    func onPhoto() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            // "Thinner materials, which are more translucent, can help people retain their context by providing a
            // visible reminder of the content that’s in the background."
            .background(.ultraThinMaterial)
    }
}

extension CGFloat {
    /// How wide a photo in a comment is at least: room for two buttons, the photo itself and the × in its corner.
    fileprivate static let attachedPhoto = 2 * touchTarget
    /// Both as in the field of Messages: `photo-messages-field`, `attachment-photo-height`.
    static let photoInField: CGFloat = 155
    fileprivate static let cornerInField: CGFloat = 12
    /// Both as after sending it in Messages: `photo-messages-sent`, `comment-photo-width`.
    fileprivate static let photoInComment: CGFloat = 252.67
    fileprivate static let cornerInComment: CGFloat = 20
    /// Both as in a report of TestFlight: https://apps.apple.com/tw/app/id899247664
    fileprivate static let photoOnPage: CGFloat = 100
    fileprivate static let cornerOnPage: CGFloat = 16
    /// The ring of iOS has to fit on it: `progress-round-ios`.
    fileprivate static let lowestPhotoOnPage: CGFloat = 58
    /// The place for a finger on the × reaches 19.4 over the right edge, and does not cover the next photo.
    fileprivate static let betweenPhotos: CGFloat = 20
    /// How far the × itself reaches over the right edge.
    fileprivate static let removeButtonBeyondPhoto: CGFloat = 8.4
}

/// Where a photo stands, which decides how large it is, how round, and where its × is.
enum PhotoPlace {
    case page, field, comment, aloneInComment

    fileprivate var corner: CGFloat {
        switch self {
        case .page: .cornerOnPage
        case .field: .cornerInField
        case .comment, .aloneInComment: .cornerInComment
        }
    }

    /// From the edges of the photo to the place for a finger, which is larger than the × in its middle.
    fileprivate var toRemoveButton: EdgeInsets {
        let half = CGFloat.touchTarget / 2
        return switch self {
        // The middle of the × is on the corner, 5.8 below the upper edge and 2.6 from the right one, as in a report of
        // TestFlight: https://apps.apple.com/tw/app/id899247664
        case .page: EdgeInsets(top: 5.8 - half, leading: 0, bottom: 0, trailing: 2.6 - half)
        // It is 14 from both edges, as in Messages: `attachment-remove-place`.
        case .field, .comment, .aloneInComment:
            EdgeInsets(top: 14 - half, leading: 0, bottom: 0, trailing: 14 - half)
        }
    }
}

extension EnvironmentValues {
    /// `CommentComposer` and `Comment` say so.
    @Entry var photoPlace = PhotoPlace.page
}
