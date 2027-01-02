import SpecRecorder
import SwiftUI

/// A small line about the state of something: grey, and red when it has failed.
struct StateText: View {
    let words: String
    let style: Font.TextStyle
    var hasFailed = false

    var body: some View {
        Text(words)
            .font(.system(style))
            .foregroundStyle(hasFailed ? RowStyle(ColorToken.errorText.color) : .value)
            .spec(
                "Text", label: words,
                tokens: [.font(style), .foreground(hasFailed ? NamedColor(.errorText) : .secondaryLabel)]
            )
    }
}
