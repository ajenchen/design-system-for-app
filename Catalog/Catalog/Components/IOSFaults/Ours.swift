import AppDesignSystem
import SwiftUI

extension EnvironmentValues {
    /// Whether a page of `IOSFaultsExamples` shows what we do instead.
    @Entry var isOurs = false
}

/// Everything of the library that the pages of `IOSFaultsExamples` with `-ours` use, and one of `IOSLayoutExamples`.
/// The other files do not import it, so what they show without this is iOS alone.
@MainActor
enum Ours {
    static func datePicker(_ name: String, _ date: Binding<Date>) -> some View {
        DatePickerRow(name, selection: date, displayedComponents: .date)
    }

    static func workingButton(_ title: String, systemImage: String? = nil) -> some View {
        Button(title, systemImage: systemImage, isWorking: true) {}
    }

    static func row(_ item: Equipment) -> some View {
        ItemRow(item.name, subtitle: item.place.name, tag: Tag(item.status.rawValue, hue: item.status.hue)) {
            Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
        }
    }

    static func writtenName(_ name: Binding<String>) -> some View {
        ItemHeader("標題", text: name)
    }

    static func segmentedBar(_ list: some View, isPresented: Bool, _ picker: some View) -> some View {
        list.segmentedBar(isPresented: isPresented) { picker }
    }

    static func columnMargins<Selection: Hashable>(_ list: List<Selection, some View>) -> some View {
        list.columnMargins()
    }
}
