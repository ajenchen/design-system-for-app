import AppDesignSystem
import SwiftUI

extension EnvironmentValues {
    /// Whether a page of `IOSFaultsExamples` shows what we do instead.
    @Entry var isOurs = false
}

/// The name in `WritingInTitle`.
struct OurWrittenName: View {
    @Binding var name: String

    var body: some View { ItemHeader("標題", text: $name) }
}

/// Everything of the library that the pages of `IOSFaultsExamples` with `-ours` use, and a page of `IOSLayoutExamples`.
/// The other files do not import it, so what they show without this is iOS alone.
@MainActor
enum Ours {
    static func datePicker(_ name: String, _ date: Binding<Date>) -> some View {
        DatePickerRow(name, selection: date, displayedComponents: .date)
    }

    static func workingButton(_ title: String) -> some View {
        Button(title, isWorking: true) {}
    }

    static func row(_ item: Equipment) -> some View {
        ItemRow(item.name, subtitle: item.place.name, tag: Tag(item.status.rawValue, hue: item.status.hue)) {
            Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
        }
    }

    static func segmentedBar(_ list: some View, isPresented: Bool, _ picker: some View) -> some View {
        list.segmentedBar(isPresented: isPresented) { picker }
    }

    static func filterMenu(_ name: String, _ value: String?) -> some View {
        FilterMenu(name, value: value) { Button("東館櫃台") {} }
    }

    static func columnMargins<Selection: Hashable>(_ list: List<Selection, some View>) -> some View {
        list.columnMargins()
    }
}
