import SwiftUI

/// Every distance between the groups of a list once: group and group, group and title of a group, title and rows, rows
/// and the text below them, that text and the next group.
private struct Groups: View {
    var body: some View {
        Section { Text("投影機") }
        Section { Text("三腳架") }
        Section { Text("補光燈") } header: { Text("攝影") } footer: { Text("最多可以借七天。") }
        Section { Text("縫紉機") } footer: { Text("第一次使用要先上課。") }
        Section("手作") { Text("木工桌") }
    }
}

struct GroupsPage: View {
    let display: NavigationBarItem.TitleDisplayMode

    var body: some View {
        NavigationStack {
            List { Groups() }
                .navigationTitle("器材借用")
                .navigationBarTitleDisplayMode(display)
                .toolbar { Button("新增", systemImage: "plus") {} }
        }
    }
}

struct SearchPage: View {
    let display: NavigationBarItem.TitleDisplayMode
    /// Whether the first group has a title.
    var isTitled = false
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if isTitled { Section("放映") { Text("布幕") } }
                Groups()
            }
                .navigationTitle("器材借用")
                .navigationBarTitleDisplayMode(display)
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        }
    }
}
