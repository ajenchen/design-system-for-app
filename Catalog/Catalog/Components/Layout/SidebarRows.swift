import AppDesignSystem
import SwiftUI

/// The first column of a wide screen, where iOS draws a list as a sidebar: only what iOS has. On an iPhone it is a
/// usual list.
struct SidebarOfIOS: View {
    @State private var chosen: String? = "投影機"

    var body: some View {
        NavigationSplitView(preferredCompactColumn: .constant(.sidebar)) {
            List(selection: $chosen) {
                row("三腳架", note: "攝影棚", symbol: "camera.aperture")
                row("投影機", note: "活動中心", symbol: "videoprojector")
            }
            .navigationTitle("器材")
        } detail: {
            Text("投影機")
        }
    }

    private func row(_ name: String, note: String, symbol: String) -> some View {
        Label {
            Text(name)
            Text(note)
        } icon: {
            Avatar(.symbol(symbol, hue: .blue), shape: .thing)
        }
        .tag(name)
    }
}

/// The same with the rows of the library, and the lines where `.pageMargins()` begins and ends.
struct SidebarOfLibrary: View {
    @State private var chosen: String? = "投影機"

    var body: some View {
        NavigationSplitView(preferredCompactColumn: .constant(.sidebar)) {
            List(selection: $chosen) {
                row("三腳架", note: "攝影棚", symbol: "camera.aperture")
                row("投影機", note: "活動中心", symbol: "videoprojector")
            }
            .overlay { MarginGuides() }
            .navigationTitle("器材")
        } detail: {
            Text("投影機")
        }
    }

    private func row(_ name: String, note: String, symbol: String) -> some View {
        ItemRow(name, subtitle: note) { Avatar(.symbol(symbol, hue: .blue), shape: .thing) }.tag(name)
    }
}
