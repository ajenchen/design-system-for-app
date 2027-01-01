import AppDesignSystem
import SwiftUI

/// Who draws the ground of a toggle that is off: a button of ours, a ground behind the toggle of iOS, or the other style.
struct ThreeWays: View {
    @State private var isOn = [true, false, true, false, true, false]

    var body: some View {
        NavigationSplitView {
            rows.navigationTitle("試拍").navigationBarTitleDisplayMode(.inline)
        } detail: {
            rows.background(Color(.systemGroupedBackground))
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                ForEach(0..<2) { place in
                    Button { isOn[place].toggle() } label: { words(place, "甲") }
                        .buttonStyle(.borderedProminent)
                        .tint(isOn[place] ? nil : Color(.secondarySystemFill))
                        .accessibilityRepresentation { Toggle("甲\(place)", isOn: $isOn[place]).toggleStyle(.button) }
                }
            }
            HStack {
                ForEach(2..<4) { place in
                    Toggle(isOn: $isOn[place]) { words(place, "乙") }
                        .toggleStyle(.button)
                        .buttonStyle(.borderedProminent)
                        .background(isOn[place] ? .clear : Color(.secondarySystemFill), in: .buttonBorder)
                }
            }
            HStack {
                ForEach(4..<6) { place in
                    let toggle = Toggle(isOn: $isOn[place]) { words(place, "丙") }.toggleStyle(.button)
                    if isOn[place] {
                        toggle.buttonStyle(.borderedProminent)
                    } else {
                        toggle.buttonStyle(.bordered).tint(.secondary)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func words(_ place: Int, _ way: String) -> some View {
        if isOn[place] { Text(way + "開著") } else { Text(way + "關著").foregroundStyle(Color.primary) }
    }
}
