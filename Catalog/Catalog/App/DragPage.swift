import AppDesignSystem
import SpecRecorder
import SwiftUI

/// Trial: the page `rows-edit` once more, with rows of iOS alone, or with ours without one of their parts.
struct DragPage: View {
    private let kind: String
    @State private var chosen: Set<String> = []
    @State private var messages = RowMessage.all

    init(kind: String) {
        self.kind = kind
        DragTrial.without = kind.hasPrefix("no") ? [String(kind.dropFirst(2)).lowercased()] : []
    }

    var body: some View {
        if kind == "ios" { page { RowOfIOSAlone(message: $0) } } else { page { ours($0) } }
    }

    private func page<Row: View>(_ row: @escaping (RowMessage) -> Row) -> some View {
        NavigationStack {
            List(selection: $chosen) {
                ForEach(messages) { message in
                    NavigationLink { Text(message.text) } label: { row(message) }
                }
                .onMove { messages.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { messages.remove(atOffsets: $0) }
            }
            .navigationTitle("訊息")
            .toolbar { EditButton() }
        }
    }

    private func ours(_ message: RowMessage) -> some View {
        ItemRow(message.id, subtitle: message.text, value: message.time, isUnread: message.isUnread) {
            Avatar(.symbol(message.symbol, hue: message.hue), shape: .thing)
        }
    }
}

private struct RowOfIOSAlone: View {
    let message: RowMessage

    var body: some View {
        Label {
            VStack(alignment: .leading) {
                HStack {
                    Text(message.id)
                    Spacer()
                    Text(message.time ?? "").foregroundStyle(.secondary)
                }
                Text(message.text).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "hammer")
        }
    }
}
