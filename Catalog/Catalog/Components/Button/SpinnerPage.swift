import AppDesignSystem
import SwiftUI
import UIKit

/// The button that works, in the sizes and looks of iOS, and the one of UIKit, which has this state itself.
struct SpinnerPage: View {
    let isSystem: Bool

    var body: some View {
        List {
            Section("實心") {
                button("取消中", size: .small, isProminent: true)
                button("送出中", size: .regular, isProminent: true)
                button("預約中", size: .large, isProminent: true)
            }
            Section("淡底") {
                button("更新中", size: .small, isProminent: false)
                button("歸還中", size: .regular, isProminent: false)
                button("報名中", size: .large, isProminent: false)
            }
            Section("只有圖示") {
                button("列印中", size: .small, isProminent: true, isIconOnly: true)
                button("下載中", size: .regular, isProminent: true, isIconOnly: true)
                button("上傳中", size: .large, isProminent: true, isIconOnly: true)
            }
        }
    }

    @ViewBuilder
    private func button(
        _ title: String, size: ControlSize, isProminent: Bool, isIconOnly: Bool = false
    ) -> some View {
        if isSystem {
            SystemButton(title: title, size: size, isProminent: isProminent, isIconOnly: isIconOnly)
        } else if isIconOnly {
            Button(title, systemImage: "printer", isWorking: true) {}
                .labelStyle(.iconOnly).buttonStyle(.borderedProminent).controlSize(size)
        } else if isProminent {
            Button(title, isWorking: true) {}.buttonStyle(.borderedProminent).controlSize(size)
        } else {
            Button(title, isWorking: true) {}.buttonStyle(.bordered).controlSize(size)
        }
    }
}

private struct SystemButton: UIViewRepresentable {
    let title: String
    let size: ControlSize
    let isProminent: Bool
    let isIconOnly: Bool

    func makeUIView(context: Context) -> UIButton {
        var configuration = isProminent ? UIButton.Configuration.borderedProminent() : .bordered()
        if !isIconOnly { configuration.title = title }
        configuration.showsActivityIndicator = true
        configuration.buttonSize = switch size {
        case .small: .small
        case .large: .large
        default: .medium
        }
        let button = UIButton(configuration: configuration)
        button.accessibilityLabel = title
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIButton, context: Context) -> CGSize? {
        uiView.intrinsicContentSize
    }
}
