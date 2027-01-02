import AppDesignSystem
import SwiftUI

/// Too long for one line beside a switch, and not for two: of three, an `ItemRow` would keep two. Words of different
/// length break at different places, so that a text that is a little wider or narrower shows.
private let longText = "把HDMI線、USB-C轉接頭和2顆AA電池放回3號櫃"

// MARK: - What iOS draws alone. No component, no number and no colour of ours.

struct RowsOfIOS: View {
    @State private var isOn = true

    var body: some View {
        List {
            Label {
                Text("投影機")
                Text("東館櫃台")
            } icon: {
                Image(systemName: "videoprojector")
            }
            Label("三腳架", systemImage: "camera.aperture")
            Toggle(isOn: $isOn) {
                Text("到期提醒")
                Text("前一天\(SampleData.time(9))")
            }
            Toggle(longText, isOn: $isOn)
            LabeledContent("狀態", value: "借出中")
            LabeledContent {
                Text("週六")
            } label: {
                Text("取件日")
                Text("\(SampleData.time(10))以後")
            }
        }
    }
}

/// The toolbar at the bottom, which iOS puts at the side of iPhone Duo.
struct BottomBarOfIOS: View {
    var body: some View {
        NavigationStack {
            List { Text("投影機") }
                .toolbar {
                    ToolbarItem(placement: .bottomBar) { Button("掃描", systemImage: "barcode.viewfinder") {} }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) { Button("新增", systemImage: "plus") {} }
                }
        }
    }
}

// MARK: - The same of ours

struct RowsOfLibrary: View {
    @State private var isOn = true

    var body: some View {
        List {
            ItemRow("投影機", subtitle: "東館櫃台") { symbol("videoprojector") }
            ItemRow("三腳架") { symbol("camera.aperture") }
            Toggle(isOn: $isOn) { ItemRow("到期提醒", subtitle: "前一天\(SampleData.time(9))") }
            Toggle(isOn: $isOn) { ItemRow(longText) }
        }
    }

    private func symbol(_ name: String) -> some View { Avatar(.symbol(name), shape: .thing, size: .inline) }
}

struct FieldAtBottom: View {
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            List { Text("投影機") }
                .columnMargins()
                .safeAreaBar(edge: .bottom) {
                    CommentComposer(text: $draft) {} buttons: { Button("加入照片", systemImage: "plus") {} }
                }
        }
    }
}

/// A page with a field for comments in an app with tabs. A tab bar at the bottom gives way, as in Photos where one
/// photo is open. At the side of an iPhone Duo it stays: TabBar.spec.md.
struct FieldInTabs: View {
    @State private var path = ["投影機"]
    @State private var draft = ""

    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                NavigationStack(path: $path) {
                    List { NavigationLink("投影機", value: "投影機") }
                        .navigationTitle("器材")
                        .navigationDestination(for: String.self) { name in
                            List { LabeledContent("取件地點", value: "東館櫃台") }
                                .columnMargins()
                                .safeAreaBar(edge: .bottom) {
                                    CommentComposer(text: $draft) {} buttons: {
                                        Button("加入照片", systemImage: "plus") {}
                                    }
                                }
                                .hidesTabBarAtBottom()
                                .navigationTitle(name)
                                .navigationBarTitleDisplayMode(.inline)
                        }
                }
            }
            Tab("課程", systemImage: "book") { List { Text("木工") } }
        }
    }
}
