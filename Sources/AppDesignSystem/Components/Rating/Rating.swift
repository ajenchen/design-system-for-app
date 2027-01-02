import SpecRecorder
import SwiftUI

/// One to five stars: shows what somebody gave, or lets somebody give them. Rules: Rating.spec.md.
public struct Rating: View {
    private enum Content {
        case shown(Int, average: Double?)
        case given(String, Binding<Int?>)
    }

    private let content: Content

    /// Shows the average of what several people gave, from 0 to 5: the number, and behind it whole stars. Divided by
    /// nobody it is no number, and counts as 0.
    public init(_ average: Double) {
        // The stars round what is written: two rows that both say 4.5 have as many.
        let average = average.isFinite ? (average * 10).rounded() / 10 : 0
        content = .shown(Int(average.rounded()), average: average)
    }

    /// Shows the stars that one person gave.
    public init(_ stars: Int) {
        content = .shown(stars, average: nil)
    }

    /// Lets somebody give one to five stars, and take them back. The value is `nil` as long as there are none.
    public init(_ title: LocalizedStringResource, value: Binding<Int?>) {
        self.init(String(localized: title), value: value)
    }

    @_disfavoredOverload
    public init(_ title: String, value: Binding<Int?>) {
        content = .given(title, value)
    }

    public var body: some View {
        switch content {
        case .shown(let given, let average): ShownRating(given: given, average: average)
        case .given(let title, let value): GivenRating(title: title, value: value)
        }
    }

    fileprivate static let stars = 1...5

    fileprivate static func spoken(_ stars: Int) -> String {
        word("\(stars)顆星", in: "Rating")
    }
}

extension View {
    /// The stars of iOS grow no further either, and so the five stay on one line. Measured: `rating-star-width`.
    fileprivate func fiveOnOneLine() -> some View {
        dynamicTypeSize(...DynamicTypeSize.accessibility4)
    }
}

private struct ShownRating: View {
    let given: Int
    let average: Double?

    /// 「4.0」 as well, as on the page of an app in the App Store.
    private var number: String? { average?.formatted(.number.precision(.fractionLength(1))) }

    var body: some View {
        (number.map { Text("\($0) \(stars)") } ?? stars)
            .writingDirection(strategy: .layoutBased)
            .fiveOnOneLine()
            .accessibilityLabel(number.map { word("\($0)顆星", in: "Rating") } ?? Rating.spoken(given))
            .spec("Rating", usage: "Rating(\(number ?? "\(given)"))")
    }

    /// A text: the row that it stands in gives it its size and its grey, and iOS decides how far the stars are apart.
    private var stars: Text {
        Rating.stars.reduce(Text(verbatim: "")) { text, star in
            Text("\(text)\(Image(systemName: star <= given ? "star.fill" : "star"))")
        }
    }
}

private struct GivenRating: View {
    /// As in the window in which iOS asks for a rating of the app. A symbol is wider than its star, so that 20 are left
    /// between the stars. Measured: `rating-star-gap`.
    private static let starToStar: CGFloat = 16

    let title: String
    @Binding var value: Int?

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        RowStack {
            // What is asked can be long and is never cut.
            Text(title).rowPart(.content)
            HStack(spacing: 0) {
                ForEach(Rating.stars, id: \.self) { star in
                    // Less on a narrow iPhone with the largest text, where the last star would leave the row.
                    if star > 1 {
                        Color.clear.frame(idealWidth: Self.starToStar, maxWidth: Self.starToStar, maxHeight: 0)
                    }
                    Button {
                        value = star
                    } label: {
                        // As large as those of iOS at every size of text. Measured: `rating-star-width`.
                        Image(systemName: star <= value ?? 0 ? "star.fill" : "star").font(.title).imageScale(.small)
                    }
                    .touchTarget()
                    .accessibilityLabel(Rating.spoken(star))
                    .accessibilityAddTraits(star <= value ?? 0 ? .isSelected : [])
                    .accessibilityActions { removal }
                }
            }
            .fiveOnOneLine()
            .rowPart(.control)
        }
        // As on a photo in Photos, where people hold it to take its rating away.
        .contentShape(.rect)
        .contextMenu { removal }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .sensoryFeedback(.selection, trigger: value)
        .spec("Rating", label: title, tokens: [.font(.title)], usage: "Rating(\"\(title)\", value: $stars)")
    }

    @ViewBuilder
    private var removal: some View {
        if isEnabled, value != nil {
            Button(word("移除評分", in: "Rating"), systemImage: "star.slash") { value = nil }
        }
    }
}
