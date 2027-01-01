import AppDesignSystem
import SwiftUI

/// PROBE, not for the work branch: what iOS makes of the words of a row in everything that can be around it.
struct ArrowsInColumns: View {
    @State private var chosen = Set(Words.allCases.map(\.rawValue))

    var body: some View {
        NavigationSplitView {
            List(selection: $chosen) {
                ForEach(Words.allCases) { words in label(words, "C").tag(words.rawValue) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("第一欄")
        } detail: {
            List {
                ForEach(Words.allCases) { words in
                    if words == .outside {
                        Button {} label: { label(words, "B") }.foregroundStyle(.primary)
                        Button {} label: { label(words, "BD") }.foregroundStyle(.primary).disabled(true)
                    } else {
                        Button {} label: { label(words, "B") }
                        Button {} label: { label(words, "BD") }.disabled(true)
                    }
                    NavigationLink {} label: { label(words, "L") }
                    NavigationLink {} label: { label(words, "LD") }.disabled(true)
                    Picker("", selection: .constant("")) { label(words, "P").tag("a") }
                        .pickerStyle(.inline).labelsHidden().disabled(true)
                }
                Button {} label: {
                    HStack {
                        Text("accent").foregroundStyle(Color.accentColor)
                        Text("tint").foregroundStyle(.tint)
                        Text("plain")
                        ProgressView(value: 0.5).accessibilityLabel("bar")
                    }
                    .tint(Color.primary)
                }
            }
            .environment(\.defaultMinListRowHeight, 10)
            .listStyle(.plain)
        }
    }

    @ViewBuilder private func label(_ words: Words, _ place: String) -> some View {
        let text = HStack {
            Text("n\(words.rawValue)\(place)")
            Text("s\(words.rawValue)\(place)").foregroundStyle(.secondary)
            Text("t\(words.rawValue)\(place)").foregroundStyle(.tertiary)
        }
        .font(.system(size: 13, weight: .heavy))
        .listRowInsets(EdgeInsets(top: 1, leading: 16, bottom: 1, trailing: 16))
        switch words {
        case .plain, .outside: text
        case .tint: text.tint(Color.primary)
        case .colour: text.foregroundStyle(Color.primary)
        case .asked: text.foregroundStyle(AskedWords())
        case .again: text.foregroundStyle(.primary)
        }
    }
}

private enum Words: Int, CaseIterable, Identifiable {
    case plain, outside, tint, colour, asked, again
    var id: Int { rawValue }
}

private struct AskedWords: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        environment.backgroundProminence == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.primary)
    }
}
