import AppDesignSystem
import SwiftUI

/// Only on a Mac, never pushed: where a name stands in a row, built in different ways, beside the title of a section.
struct TrialPlace: View {
    let way: String

    @State private var name = "屋頂菜園換土"

    var body: some View {
        let list = List {
            head
            Section { LabeledContent("集合地點", value: "東館屋頂") }
            Section { LabeledContent("名額", value: "還有4個") }
        }
        if way == "envlist" {
            list.environment(\.defaultMinListRowHeight, 0).environment(\.defaultMinListHeaderHeight, 0)
        } else {
            list
        }
    }

    private let long = "屋頂菜園換土和堆肥工作坊，帶一盆自己種的香草回家"

    @ViewBuilder private var head: some View {
        switch way {
        case "title":
            Section {} header: { words.listRowInsets([.horizontal, .bottom], 0) }
        case "footer":
            Section {} footer: { words.listRowInsets([.horizontal, .bottom], 0) }
        case "envs":
            Section {
                row().environment(\.defaultMinListRowHeight, 0)
            } header: {
                empty.environment(\.defaultMinListHeaderHeight, 0)
            }
            .listSectionMargins(.horizontal, 0)
        case "envsection":
            Section { row() } header: { empty }
                .listSectionMargins(.horizontal, 0)
                .environment(\.defaultMinListRowHeight, 0)
                .environment(\.defaultMinListHeaderHeight, 0)
        case _ where way.hasPrefix("name"):
            Section {
                place(named)
            } header: {
                empty.environment(\.defaultMinListHeaderHeight, 0)
            }
            .listSectionMargins(.horizontal, 0)
        case "envlist":
            Section { row() } header: { empty }.listSectionMargins(.horizontal, 0)
        case "inset":
            Section { row(top: 10).environment(\.defaultMinListRowHeight, 0) }
                .listSectionMargins(.horizontal, 0)
                .listSectionMargins(.top, 0)
        case "insetsection":
            Section { row(top: 10) }
                .listSectionMargins(.horizontal, 0)
                .listSectionMargins(.top, 0)
                .environment(\.defaultMinListRowHeight, 0)
        default:
            Section { row(top: 10) }
                .listSectionMargins(.horizontal, 0)
                .listSectionMargins(.vertical, 0)
        }
    }

    private func row(top: CGFloat = 0) -> some View {
        words
            .pageMargins()
            .listRowInsets(EdgeInsets(top: top, leading: 0, bottom: 0, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    private func place(_ content: some View) -> some View {
        content
            .pageMargins()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
    }

    @ViewBuilder private var named: some View {
        let field = NameField("標題", text: way.hasSuffix("long") ? .constant(long) : $name).font(.title2.weight(.semibold))
            .fixedSize(horizontal: false, vertical: way.contains("fixed"))
        if way.contains("head") {
            HStack(alignment: .top) { field }.fixedSize(horizontal: false, vertical: true)
        } else {
            field
        }
    }

    private var empty: some View {
        Color.clear.frame(height: 0).accessibilityHidden(true).listRowInsets([.horizontal, .bottom], 0)
    }

    private var words: some View {
        TextField("標題", text: $name, axis: .vertical)
            .font(.title2.weight(.semibold))
            .foregroundStyle(Color.primary)
    }
}

/// Sideways rows of iOS alone, kept out of the column with the clock in different ways.
struct TrialRows: View {
    @Environment(\.pixelLength) private var pixel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                row("plain")
                row("pixel").padding(.trailing, pixel)
                row("clipped").clipped()
                HStack(spacing: 0) { row("beside"); Color.clear.frame(width: 0, height: 1) }
                row("safe").safeAreaPadding(.trailing, pixel)
            }
        }
    }

    private func row(_ name: String) -> some View {
        ScrollView(.horizontal) {
            HStack { ForEach(1...12, id: \.self) { Button("\(name) \($0)") {} } }.buttonStyle(.bordered)
        }
    }
}
