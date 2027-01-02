import SpecRecorder
import SwiftUI

/// The page with which the apps of iOS begin: a title, a few points and one button at the bottom. For the first start,
/// for what is new after an update, and where people choose how to sign in. With a picture it is the page before iOS
/// asks for access. Put it into a sheet. Rules: Welcome.spec.md.
public struct WelcomePage<Points: View, Action: View>: View {
    private let title: String
    private let message: String?
    private let points: Points
    private let action: Action
    /// The points are a picture above the title, as on the page of Reminders before iOS asks for notifications.
    private var isPicture = false

    @State private var sheet = SheetSize()
    /// At the largest sizes the button is the end of the page and covers no text. iOS does the same.
    @Environment(\.dynamicTypeSize.isAccessibilitySize) private var endsWithButton

    /// - Parameters:
    ///   - message: One more sentence, in grey below the title.
    ///   - points: One to three `WelcomePoint`s.
    ///   - action: One button. The page gives it its place, its size and its colour.
    public init(
        _ title: LocalizedStringResource,
        message: LocalizedStringResource? = nil,
        @ViewBuilder points: () -> Points,
        @ViewBuilder action: () -> Action
    ) {
        self.init(
            String(localized: title), message: message.map { String(localized: $0) }, points: points, action: action
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        message: String? = nil,
        @ViewBuilder points: () -> Points,
        @ViewBuilder action: () -> Action
    ) {
        self.title = title
        self.message = message
        self.points = points()
        self.action = action()
    }

    /// The page before iOS asks for access.
    ///
    /// - Parameter picture: What people get, not the question of iOS. It fills the upper part of the page. VoiceOver
    ///   passes over it.
    public init(
        _ title: LocalizedStringResource,
        message: LocalizedStringResource,
        picture: Points,
        @ViewBuilder action: () -> Action
    ) {
        self.init(String(localized: title), message: String(localized: message), points: { picture }, action: action)
        isPicture = true
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if isPicture { pictureAndText } else { content }
                if endsWithButton, hasButton { button }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        // At the largest text a line can end where the sheet ends, and then nothing else says that the button is below.
        // "You should call this method whenever you bring the scroll view to front":
        // https://developer.apple.com/documentation/uikit/uiscrollview/flashscrollindicators()
        .scrollIndicatorsFlash(onAppear: true)
        .safeAreaBar(edge: .bottom) {
            if !endsWithButton, hasButton { button }
        }
        // On iPad a sheet is glass. The first pages of iOS are not: `welcome-calendar`.
        .background(Color(.systemBackground))
        .onGeometryChange(for: SheetSize.self) { SheetSize($0) } action: { sheet = $0 }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: WelcomeMetrics.titleToPoint) {
            VStack(alignment: .leading, spacing: WelcomeMetrics.titleToMessage) {
                Text(title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .spec("Text", label: title, tokens: [.font(.title2, weight: .bold)])
                if let message {
                    Text(message)
                        .font(.title2)
                        .foregroundStyle(Color(.secondaryLabel))
                        .spec(
                            "Text", label: message,
                            tokens: [.font(.title2), .foreground("Color(.secondaryLabel)", Color(.secondaryLabel))]
                        )
                }
            }
            if hasButton {
                VStack(alignment: .leading, spacing: WelcomeMetrics.pointToPoint) { points }
            } else {
                ways
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .specContent()
        .padding(.horizontal, sheet.textEdge)
        .padding(.top, sheet.barToTitle)
        .spec(
            "WelcomePage",
            label: title,
            tokens: [
                .spacing("WelcomeMetrics.edge", sheet.textEdge),
                .spacing("WelcomeMetrics.titleToPoint", WelcomeMetrics.titleToPoint),
                .spacing("WelcomeMetrics.pointToPoint", WelcomeMetrics.pointToPoint),
            ],
            usage: "WelcomePage(\"\(title)\"\(message == nil ? "" : ", message: \"…\"")) { … } action: { … }"
        )
    }

    private var ways: some View {
        VStack(spacing: WelcomeMetrics.wayToWay) { points }
            .buttonStyle(.bordered)
            // The usual one is 34 high. The HIG: "As a general rule, a button needs a hit region of at least 44x44 pt".
            .controlSize(.large)
            // As wide as the title: `signin-account`.
            .buttonSizing(.flexible)
    }

    private var pictureAndText: some View {
        VStack(spacing: 0) {
            points
                .frame(maxWidth: .infinity)
                // As in Reminders: `permission-notifications`.
                .frame(height: sheet.height * WelcomeMetrics.pictureHeight)
                .clipped()
                .accessibilityHidden(true)
            VStack(spacing: WelcomeMetrics.titleToSentence) {
                Text(title)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                    .spec("Text", label: title, tokens: [.font(.title, weight: .bold)])
                if let message {
                    Text(message)
                        .font(.title2)
                        .foregroundStyle(Color(.secondaryLabel))
                        .spec(
                            "Text", label: message,
                            tokens: [.font(.title2), .foreground("Color(.secondaryLabel)", Color(.secondaryLabel))]
                        )
                }
            }
            .multilineTextAlignment(.center)
            .specContent()
            .padding(.horizontal, WelcomeMetrics.sentenceEdge)
            .padding(.top, sheet.pictureToTitle)
        }
        .spec(
            "WelcomePage",
            label: title,
            tokens: [
                .spacing("WelcomeMetrics.sentenceEdge", WelcomeMetrics.sentenceEdge),
                .spacing("WelcomeMetrics.pictureToTitle", sheet.pictureToTitle),
                .spacing("WelcomeMetrics.titleToSentence", WelcomeMetrics.titleToSentence),
            ],
            usage: "WelcomePage(\"\(title)\", message: \"…\", picture: …) { … }"
        )
    }

    private var hasButton: Bool { Action.self != EmptyView.self }

    private var button: some View {
        action
            .buttonStyle(.glassProminent)
            // The first pages of iOS have the large one: `welcome-calendar`.
            .controlSize(.large)
            .buttonSizing(.flexible)
            .fontWeight(.semibold)
            .frame(maxWidth: isPicture ? WelcomeMetrics.widestBelowPicture : WelcomeMetrics.widestButton)
            .specContent()
            .padding(.horizontal, WelcomeMetrics.edge)
            .padding(.top, isPicture ? WelcomeMetrics.sentenceToButton : WelcomeMetrics.contentToButton)
            .padding(.bottom, sheet.buttonToSafeArea)
    }
}

public extension WelcomePage where Action == EmptyView {
    /// The page on which people choose how to sign in.
    ///
    /// - Parameter ways: One button for each way. They stand directly below the message, and the page gives them their
    ///   size and their look.
    init(
        _ title: LocalizedStringResource,
        message: LocalizedStringResource,
        @ViewBuilder ways: () -> Points
    ) {
        self.init(String(localized: title), message: String(localized: message), points: ways) { EmptyView() }
    }
}

/// iOS counts the distances of the title and the button from the edges of the sheet, not from its title bar or from the
/// home indicator.
private struct SheetSize: Equatable {
    var width: CGFloat = 0
    var height: CGFloat = 0
    var top: CGFloat = 0
    var bottom: CGFloat = 0

    init() {}

    init(_ geometry: GeometryProxy) {
        top = geometry.safeAreaInsets.top
        bottom = geometry.safeAreaInsets.bottom
        width = geometry.size.width
        height = geometry.size.height + top + bottom
    }

    var textEdge: CGFloat { width < WelcomeMetrics.wideSheet ? WelcomeMetrics.edge : WelcomeMetrics.wideEdge }
    var barToTitle: CGFloat { max(0, height * WelcomeMetrics.topToTitle - top) }
    var buttonToSafeArea: CGFloat { max(0, WelcomeMetrics.edge - bottom) }
    var pictureToTitle: CGFloat {
        height < WelcomeMetrics.lowSheet ? WelcomeMetrics.lowPictureToTitle : WelcomeMetrics.pictureToTitle
    }
}

/// One thing that a `WelcomePage` tells: a symbol, a few words and one sentence. The symbol has the main colour;
/// another one comes from `.tint(_:)`.
public struct WelcomePoint: View {
    private let title: String
    private let message: String
    private let systemImage: String

    @ScaledMetric private var boxSide = WelcomeMetrics.symbolBox

    public init(_ title: LocalizedStringResource, systemImage: String, message: LocalizedStringResource) {
        self.init(String(localized: title), systemImage: systemImage, message: String(localized: message))
    }

    @_disfavoredOverload
    public init(_ title: String, systemImage: String, message: String) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
    }

    public var body: some View {
        // Not a row of a list: iOS puts the square of the symbol at the top of the text here, `welcome-symbol-top`.
        HStack(alignment: .top, spacing: WelcomeMetrics.symbolToText) {
            FittedSymbol(name: systemImage)
                .frame(width: boxSide, height: boxSide)
                .padding(.top, WelcomeMetrics.textToSymbolTop)
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .foregroundStyle(Color(.secondaryLabel))
            }
        }
        .padding(.leading, WelcomeMetrics.edgeToSymbol)
        .accessibilityElement(children: .combine)
        .spec(
            "WelcomePoint",
            label: title,
            tokens: [
                .font(.headline),
                .size("WelcomeMetrics.symbolBox", boxSide),
                .spacing("WelcomeMetrics.symbolToText", WelcomeMetrics.symbolToText),
            ],
            usage: "WelcomePoint(\"\(title)\", systemImage: \"\(systemImage)\", message: \"…\")"
        )
    }
}

/// A symbol in a square as iOS fits it: with the room that every symbol has around it, so that a round one looks as
/// large as a wide one. `resizable()` leaves that room out. In the colour of `.tint(_:)`.
private struct FittedSymbol: UIViewRepresentable {
    let name: String

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        view.image = UIImage(systemName: name)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIImageView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }
}

/// The distances of the page with which Reminders, Calendar, Shortcuts, Fitness and News of iOS begin. They are the
/// same in all five. Measures: Welcome.measures.json.
enum WelcomeMetrics {
    /// From the sides to the title, the points and the button, and from the button to the lower edge of the sheet.
    static let edge: CGFloat = 38
    /// From the sides to the text in a wide sheet: iOS has 38 in one of 580 and 88 in those of 624 and 653.
    static let wideEdge: CGFloat = 88
    /// Between 580 and 624. Where it changes is ours: Welcome.spec.md, 不是 iOS 給的.
    static let wideSheet: CGFloat = 600
    /// On an iPad 326. An open iPhone Duo has 400 in a sheet of the same width: `welcome-reminders`. An upright iPhone
    /// has no room for more than 326. A turned one is not measured, and gets 400 like the other iPhone.
    @MainActor static var widestButton: CGFloat { UIDevice.current.userInterfaceIdiom == .pad ? 326 : 400 }
    /// A part of the height: 73 of 812, 63 of 698, 67.5 of 752.
    static let topToTitle: CGFloat = 0.09
    static let titleToMessage: CGFloat = 1
    static let titleToPoint: CGFloat = 26
    static let pointToPoint: CGFloat = 22
    /// iOS draws every symbol into a square, 4 further in than the title and 2 below the top of the text. The square
    /// grows with the text, what is around it stays.
    static let symbolBox: CGFloat = 40
    static let edgeToSymbol: CGFloat = 4
    static let textToSymbolTop: CGFloat = 2
    static let symbolToText: CGFloat = 14
    /// From where the content fades out down to the button.
    static let contentToButton: CGFloat = 24
    /// Between two ways to sign in, as in Settings: `signin-account`.
    static let wayToWay: CGFloat = 17

    // The page of Reminders before iOS asks for notifications.
    /// A part of the height: 353 of 802.
    static let pictureHeight: CGFloat = 0.44
    static let pictureToTitle: CGFloat = 32
    /// In a low sheet: iOS has 16 in one of 641, on an open iPhone Duo, and 32 in those of 802 and 840.
    static let lowPictureToTitle: CGFloat = 16
    /// Between 641 and 802. Where it changes is ours: Welcome.spec.md, 不是 iOS 給的.
    static let lowSheet: CGFloat = 720
    static let titleToSentence: CGFloat = 4
    /// The same in every sheet. The sentence of Reminders has three lines in one of 402 and two in those of 624 and 653,
    /// as with 72. Its width, 252 and 378, is not the room that it has: iOS makes the lines of a short text equally long.
    /// So iOS says only that it is not more than 74.8: PermissionRequest.spec.md, 不是 iOS 給的.
    static let sentenceEdge: CGFloat = 72
    /// At the largest sizes of text, where the button follows the sentence: `permission-sentence-button`.
    static let sentenceToButton: CGFloat = 16
    /// Only a wide sheet has room for it: `permission-button-width-duo`.
    static let widestBelowPicture: CGFloat = 360
}
