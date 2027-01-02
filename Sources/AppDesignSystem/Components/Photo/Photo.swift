import SpecRecorder
import SwiftUI

/// `AsyncImage` in a frame that is the same while it loads, when the picture is there, when there is none and when it
/// failed, so that nothing around it moves. Rules: Photo.spec.md.
public struct Photo: View {
    /// As round as a section of a list, like the photos of a place in Maps: `maps-place`. Measured: `photo-corner`.
    private static let corner: CGFloat = 26
    /// Beside a title, like the covers of playlists in Music, 66 wide, and of Podcasts, 90 wide: `Photo.spec.md`.
    static let cornerInRow: CGFloat = 4
    /// With a name on it, like the albums in Photos: https://support.apple.com/zh-tw/guide/iphone/iph4f36c4148/ios
    private static let cornerWithName: CGFloat = 16
    /// How dark the shadow below an album is there, from the pixels of `photos-collections-albums`.
    private static let shadow = 0.15

    private let description: String?
    private let url: URL?
    private let aspectRatio: CGFloat?
    private let contentMode: ContentMode
    private let isRounded: Bool
    private let name: String?

    @Environment(\.redactionReasons) private var redactionReasons
    @Environment(\.photoIsInButton) private var isInButton
    @Environment(\.photoIsInRow) private var isInRow

    /// - Parameters:
    ///   - description: What the picture shows, for VoiceOver. `nil` when the text next to it already says so.
    ///   - url: `nil` when there is no picture.
    ///   - aspectRatio: Width divided by height, as the pictures have it: this is what keeps the place free before they
    ///     are there. `nil` fills the frame it is given.
    ///   - contentMode: `.fill` cuts off what does not fit, `.fit` shows the whole picture with nothing behind it.
    ///   - isRounded: Turn it off for a picture that reaches the edges of the screen.
    ///   - name: What people look for in a grid of photos, written on the photo like the name of an album in Photos.
    public init(
        _ description: LocalizedStringResource?,
        url: URL?,
        aspectRatio: CGFloat?,
        contentMode: ContentMode = .fill,
        isRounded: Bool = true,
        name: LocalizedStringResource? = nil
    ) {
        self.init(
            description.map { String(localized: $0) }, url: url, aspectRatio: aspectRatio, contentMode: contentMode,
            isRounded: isRounded, name: name.map { String(localized: $0) }
        )
    }

    @_disfavoredOverload
    public init(
        _ description: String?,
        url: URL?,
        aspectRatio: CGFloat?,
        contentMode: ContentMode = .fill,
        isRounded: Bool = true,
        name: String? = nil
    ) {
        self.description = description
        self.url = url
        // A picture of 0 by 0 has none.
        self.aspectRatio = aspectRatio.map { $0.isFinite && $0 > 0 ? $0 : 1 }
        self.contentMode = contentMode
        self.isRounded = isRounded
        self.name = name
    }

    public var body: some View {
        frame
            .overlay { content }
            .overlay { if let name { NameOnPhoto(name: name) } }
            .clipShape(shape)
            .shadow(color: name == nil ? .clear : .black.opacity(Self.shadow), radius: 20, y: 8)
            .contentShape(shape)
            .spec("Photo", label: description ?? "", usage: usage)
    }

    /// It takes the room that it gets.
    @ViewBuilder private var frame: some View {
        let room = Color.clear.accessibilityHidden(true)
        if let aspectRatio {
            room.aspectRatio(aspectRatio, contentMode: .fit)
        } else {
            room
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
    }

    /// A whole picture loses no corner either, as an opened photo in Photos:
    /// https://support.apple.com/zh-tw/guide/iphone/iph3d267610/ios
    private var corner: CGFloat {
        if !isRounded || contentMode == .fit { return 0 }
        if isInRow { return Self.cornerInRow }
        return name == nil ? Self.corner : Self.cornerWithName
    }

    @ViewBuilder private var content: some View {
        if redactionReasons.contains(.placeholder) {
            stillLoading
        } else if let url {
            ImageLoadedAgain(url: url) { phase, load in
                switch phase {
                case .success(let image): picture(image)
                case .failure: failure(load).inEmptyPlace().preference(key: PhotoHasFailed.self, value: true)
                default: stillLoading
                }
            }
        } else {
            described(NoPictureSymbol(), state: word("沒有照片", in: "Photo")).inEmptyPlace()
        }
    }

    private var stillLoading: some View {
        described(NoPictureSymbol(), state: word("正在載入照片", in: "Photo")).inEmptyPlace()
    }

    private func picture(_ image: Image) -> some View {
        // On a clear color, so that what is cut off counts neither for touches nor for the frame of VoiceOver.
        described(
            Color.clear
                .overlay {
                    image.resizable().aspectRatio(contentMode: contentMode)
                        .accessibilityIgnoresInvertColors()
                        .allowsHitTesting(false)
                }
        )
    }

    /// What iOS shows on a page without content, for a photo that stands alone and has room for it. Elsewhere the place
    /// only stays empty, as in Maps: `unreachable-maps-place-3-below-1`.
    @ViewBuilder private func failure(_ load: @escaping () -> Void) -> some View {
        if isInButton || isInRow {
            emptyAfterFailure
        } else {
            // Only the height counts. Beside the words iOS leaves more than a small photo has, and there it breaks them.
            ViewThatFits(in: .vertical) {
                unavailable(load) { Label(failed, systemImage: "exclamationmark.triangle") }
                // Two photos in a row on iPhone have no room for the symbol, but for the words and the button. iOS makes
                // the title bold only beside a symbol: `photo-states`.
                unavailable(load) { Text(failed).bold() }
                emptyAfterFailure
            }
        }
    }

    private func unavailable(_ load: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        ContentUnavailableView(label: label, actions: {
            Button(word("再試一次"), action: load)
                .touchTarget()
                .accessibilityIdentifier("Photo.retry")
        })
        // Which photo is missing: VoiceOver says the name of a group when it comes into it.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(description ?? "")
    }

    /// Nobody sees that something is missing here, so VoiceOver says it also for a picture without a description.
    private var emptyAfterFailure: some View {
        described(NoPictureSymbol(), state: failed, isAlwaysSpoken: true)
    }

    private var failed: String { word("無法載入照片", in: "Photo") }

    private func described(_ content: some View, state: String = "", isAlwaysSpoken: Bool = false) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(description ?? state)
            .accessibilityValue(description == nil ? "" : state)
            .accessibilityAddTraits(.isImage)
            .accessibilityHidden(description == nil && !isAlwaysSpoken)
    }

    private var usage: String {
        var arguments = [description.map { "\"\($0)\"" } ?? "nil", "url: photo.url"]
        if let aspectRatio {
            arguments.append("aspectRatio: \(Self.names[aspectRatio] ?? "\(aspectRatio)")")
        } else {
            arguments.append("aspectRatio: nil")
        }
        if contentMode == .fit { arguments.append("contentMode: .fit") }
        if !isRounded { arguments.append("isRounded: false") }
        if let name { arguments.append("name: \"\(name)\"") }
        return "Photo(\(arguments.joined(separator: ", ")))"
    }

    private static let names: [CGFloat: String] = [16 / 9: "16 / 9", 4 / 3: "4 / 3", 1: "1", 3 / 4: "3 / 4"]
}

/// What Maps shows in the place of a photo that is not there: `unreachable-maps-place-3-below-1`.
private struct NoPictureSymbol: View {
    /// 42 wide in a place of 171 by 171 there.
    private static let share: CGFloat = 42 / 171

    var body: some View {
        GeometryReader { place in
            Image(systemName: "photo.fill.on.rectangle.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color(.systemGray3))
                .frame(width: min(place.size.width, place.size.height) * Self.share)
                .frame(width: place.size.width, height: place.size.height)
        }
        // iOS would draw a grey box over the symbol.
        .unredacted()
    }
}

/// White on a photo that gets darker below its middle, at the lower left, in as many lines as it needs, like the name
/// of an album in Photos: https://support.apple.com/zh-tw/guide/iphone/iph4f36c4148/ios, `photos-collections-standard`.
struct NameOnPhoto: View {
    /// Measured: `photo-name-left`, `photo-name-bottom`.
    private static let inset = EdgeInsets(top: 0, leading: 14, bottom: 11, trailing: 14)
    /// How dark the lower edge is there.
    private static let shade = 0.5
    /// With Increase Contrast the name has an even layer of its own. From 0.535 on, white has 4.5 to 1 even on a white
    /// photo, and that is what Apple asks for at this size: Photo.spec.md.
    private static let layer = 0.54

    let name: String

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        LinearGradient(colors: [.clear, .black.opacity(Self.shade)], startPoint: .center, endPoint: .bottom)
            .overlay(alignment: .bottomLeading) {
                Text(name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .padding(Self.inset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        if contrast == .increased {
                            // As far above the name as below it.
                            Color.black.opacity(Self.layer).padding(.top, -Self.inset.bottom)
                        }
                    }
            }
            .accessibilityIgnoresInvertColors()
            .allowsHitTesting(false)
    }
}

private extension View {
    /// As pale as the place of a photo in Maps: `unreachable-maps-place-3-below-1`.
    func inEmptyPlace() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.tertiarySystemFill))
    }
}

/// `AsyncImage` that loads again by itself what failed: when it comes back on the screen, and when the network is back.
struct ImageLoadedAgain<Content: View>: View {
    let url: URL?
    /// The second one loads it again.
    @ViewBuilder let content: (AsyncImagePhase, @escaping () -> Void) -> Content

    @State private var attempt = 0
    /// Also while it still loaded: iOS 26 can stop that and leave it failed. iOS 27.3 loads it again by itself.
    @State private var wasAway = false

    var body: some View {
        let load = {
            wasAway = false
            attempt += 1
        }
        AsyncImage(url: url) { phase in
            if let error = phase.error {
                content(phase, load)
                    .onAppear { if !wasAway, attempt == 0, error.isCancelled { load() } }
                    .task { await loadWhenItIsBack() }
                    .onNetworkReturn(isOffline: error.waitsForNetwork) { load() }
            } else {
                content(phase, load)
            }
        }
        // A new identity is the only way to make it load again.
        .id(attempt)
        .onDisappear { wasAway = true }
    }

    /// iOS 27.3 loads what failed by itself as soon as it is back. Then the words that it failed go away, and this ends with
    /// them: to load it here as well would ask for it twice.
    private func loadWhenItIsBack() async {
        guard wasAway else { return }
        wasAway = false
        try? await Task.sleep(for: .seconds(0.1))
        if !Task.isCancelled { attempt += 1 }
    }
}

private extension Error {
    /// iOS 26 can stop a photo in a list before anybody sees it: https://developer.apple.com/forums/thread/682498
    var isCancelled: Bool { (self as? URLError)?.code == .cancelled }
}

/// Tells a view around the photo that VoiceOver knows by another name, such as `AttachmentThumbnail`.
struct PhotoHasFailed: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    /// For photos in the label of a button or link: the place of one that cannot be loaded stays empty, because 再試一次
    /// would be a button inside a button.
    public func photoInButton() -> some View {
        environment(\.photoIsInButton, true)
    }
}

extension EnvironmentValues {
    @Entry var photoIsInButton = false
    /// `ItemRow` says so.
    @Entry var photoIsInRow = false
}
