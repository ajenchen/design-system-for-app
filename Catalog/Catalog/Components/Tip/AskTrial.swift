import AppDesignSystem
import CoreLocation
import CoreLocationUI
import SwiftUI
import UIKit

/// Temporary: whether the words on the button for the current location grow with the text size of the phone, and which
/// keyboard iOS opens for an e-mail address when the phone writes Chinese.
struct AskTrial: View {
    let way: String
    @State private var mail = "he.example.com"
    @FocusState private var isWriting: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 17

    var body: some View {
        if way.hasPrefix("trial-location") {
            List {
                Section { location } footer: { Text("按了才看一次你在哪裡。") }
            }
        } else {
            Form { field.focused($isWriting) }
                .task { isWriting = true }
        }
    }

    @ViewBuilder private var location: some View {
        switch way.split(separator: "-").last {
        case "plain": button
        case "body": button.font(.body)
        case "sized": button.font(.system(size: size))
        case "large": button.controlSize(.large)
        default: LocationOfUIKit(size: size).fixedSize()
        }
    }

    private var button: some View {
        LocationButton(.currentLocation) {}
            .tint(.accentColor).labelStyle(.titleAndIcon).symbolVariant(.fill)
    }

    @ViewBuilder private var field: some View {
        switch way.split(separator: "-").last {
        case "address": mailField.textContentType(.emailAddress).keyboardType(.emailAddress)
        case "username": mailField.textContentType(.username).keyboardType(.emailAddress)
        case "keyboard": mailField.keyboardType(.emailAddress)
        default: mailField.textContentType(.emailAddress).keyboardType(.asciiCapable)
        }
    }

    private var mailField: some View {
        TextField("電子郵件", text: $mail).textInputAutocapitalization(.never).autocorrectionDisabled()
    }
}

private struct LocationOfUIKit: UIViewRepresentable {
    let size: CGFloat

    func makeUIView(context: Context) -> CLLocationButton {
        let button = CLLocationButton()
        button.icon = .arrowFilled
        button.label = .currentLocation
        button.cornerRadius = 20
        return button
    }

    func updateUIView(_ button: CLLocationButton, context: Context) { button.fontSize = size }
}
