import SwiftUI
import UIKit

public extension Button where Label == WorkingButtonLabel {
    /// A button that shows progress while what it started is still going on, as `showsActivityIndicator` does in UIKit.
    /// It works with every button style. Rules: Button.spec.md.
    init(
        _ title: LocalizedStringResource,
        systemImage: String? = nil,
        role: ButtonRole? = nil,
        isWorking: Bool,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(
            String(localized: title), systemImage: systemImage, role: role, isWorking: isWorking, action: action
        )
    }

    /// The same button with a title that is data, such as the name of a place.
    @_disfavoredOverload
    init(
        _ title: String,
        systemImage: String? = nil,
        role: ButtonRole? = nil,
        isWorking: Bool,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) {
            WorkingButtonLabel(title: title, systemImage: systemImage, isWorking: isWorking)
        }
    }
}

/// The text of a button that can show progress. The progress takes the place of the symbol.
public struct WorkingButtonLabel: View {
    let title: String
    let systemImage: String?
    let isWorking: Bool

    @Environment(\.controlSize) private var controlSize

    public var body: some View {
        if isWorking, systemImage == nil {
            // Not a `Label`: a list gives the symbol of a label the accent colour, and nobody sees blue on blue.
            HStack {
                progress.accessibilityHidden(true)
                Text(title)
            }
        } else if isWorking {
            // A `Label`, so that it can show only the symbol. VoiceOver says the title then too.
            Label {
                Text(title)
            } icon: {
                progress.accessibilityHidden(true)
            }
            .accessibilityLabel(title)
        } else if let systemImage {
            Label(title, systemImage: systemImage)
        } else {
            Text(title)
        }
    }

    private var progress: some View {
        ButtonSpinner(line: controlSize == .small || controlSize == .mini ? .subheadline : .body)
    }
}

/// By itself it is grey, which nobody sees on a filled button. As in the button of UIKit it is as high as one line of the
/// text, so the button does not get higher.
struct ButtonSpinner: View {
    let line: UIFont.TextStyle

    @State private var drawn: CGFloat?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let height = line.font(at: dynamicTypeSize).lineHeight
        ProgressView()
            // iOS takes its own grey: iosfaults-spinner-in-button.
            .tint(ForegroundStyle())
            // iOS takes the large one in a large button: iosfaults-spinner-in-button.
            .controlSize(.regular)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { drawn = $0 }
            .scaleEffect(height / (drawn ?? height))
            .frame(width: height, height: height)
    }
}
