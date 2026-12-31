import AppDesignSystem
import SwiftUI

/// The workshops of a community centre. One list beside one workshop on a wide screen, one after the other on a phone.
struct WorkshopsView: View {
    @State private var workshops = Workshop.examples
    @State private var selection: Workshop.ID?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            List(workshops, selection: $selection) { workshop in
                NavigationLink(value: workshop.id) {
                    ItemRow(workshop.title, tag: workshop.status.tag) {
                        Avatar(.symbol(workshop.symbol, hue: workshop.hue), shape: .thing)
                    }
                }
            }
            .navigationTitle("工作坊")
        } detail: {
            if let index = workshops.firstIndex(where: { $0.id == selection }) {
                WorkshopDetail(workshop: $workshops[index]).id(selection)
            } else {
                NoSelection("未選取工作坊")
            }
        }
        // Beside the list the first one is open, as in Contacts.
        .onChange(of: width, initial: true) {
            if width == .regular, selection == nil { selection = workshops.first?.id }
        }
    }
}

/// The page of one workshop: what it is and the button to take part, as the page of an app in the App Store.
private struct WorkshopDetail: View {
    @Binding var workshop: Workshop

    var body: some View {
        List {
            ItemHeader(workshop.title, subtitle: "由\(workshop.teacher)帶領") {
                Avatar(.symbol(workshop.symbol, hue: workshop.hue), shape: .thing, size: .header)
            } actions: {
                Button(workshop.status == .registered ? "取消報名" : "報名") {
                    workshop.status = workshop.status == .registered ? .open : .registered
                }
                .buttonStyle(.borderedProminent)
                .disabled(workshop.status == .full)
            }
            Section {
                LabeledContent("時間", value: workshop.time)
                LabeledContent("地點", value: workshop.place)
                LabeledContent("狀態") { Text(workshop.status.title) }
            } footer: {
                if workshop.status == .full { Text("這一場已經額滿。") }
            }
        }
        .navigationTitle(workshop.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension Workshop.Status {
    @MainActor var tag: Tag { Tag(title, hue: hue) }
}
