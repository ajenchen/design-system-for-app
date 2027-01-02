import SpecRecorder
import SwiftUI
import UIKit

/// Trial: the page of `testMarksStayWhenARowIsMoved` once more, with rows of iOS alone, with ours, and with ours without
/// one of their parts.
public struct DragPage: View {
    public static let kinds = [
        "ours", "ios", "iosChanging", "iosHeight", "noReader", "noMarks", "noGrip", "noHeight", "noArrow", "noSpec",
    ]

    /// Since a row was picked up the last time.
    static var notes: [String] { DragTrial.notes }

    private let kind: String
    /// For a test without a finger.
    private let mode: Binding<EditMode>?
    @State private var chosen: Set<String> = []
    @State private var messages = DragMessage.all

    public init(_ kind: String, mode: Binding<EditMode>? = nil) {
        self.kind = kind
        self.mode = mode
        DragTrial.without = kind.hasPrefix("no") ? [String(kind.dropFirst(2)).lowercased()] : []
        DragTrial.listen()
    }

    public var body: some View {
        // Not around a single row: in one side of an `if` the arrow does not hear where it stands.
        if kind.hasPrefix("ios") {
            page { RowOfIOS(message: $0, kind: kind) }
        } else {
            page { row($0) }
        }
    }

    private func page<Row: View>(_ row: @escaping (DragMessage) -> Row) -> some View {
        NavigationStack {
            List(selection: $chosen) {
                ForEach(messages) { message in
                    NavigationLink {
                        Text(message.text)
                    } label: {
                        row(message)
                    }
                }
                .onMove { from, to in
                    DragTrial.note("the app moves \(Array(from)) to \(to)")
                    messages.move(fromOffsets: from, toOffset: to)
                }
                .onDelete { messages.remove(atOffsets: $0) }
            }
            .transformEnvironment(\.editMode) { if let mode { $0 = mode } }
            .navigationTitle("訊息")
            .toolbar { EditListButton() }
        }
    }

    private func row(_ message: DragMessage) -> some View {
        ItemRow(message.id, subtitle: message.text, value: message.time, isUnread: message.isUnread) {
            Avatar(.symbol(message.symbol, hue: message.hue), shape: .thing)
        }
    }
}

private struct DragMessage: Identifiable {
    let id: String
    let text: String
    let time: String
    var isUnread = false
    let symbol: String
    let hue: Hue

    static let all = [
        DragMessage(
            id: "星空觀察社", text: "星期六的雲很多，我們想改到星期一晚上再看一次月亮，還望遠鏡的時候會一起把腳架擦乾淨。",
            time: "上午9:12", isUnread: true, symbol: "moon.stars", hue: .indigo
        ),
        DragMessage(id: "週末木工班", text: "充電電鑽還了", time: "昨天", symbol: "hammer", hue: .amber),
        DragMessage(
            id: "屋頂菜園", text: "番茄苗放在屋頂的棚子裡，記得先澆水，星期三下午再一起把架子搭起來。",
            time: "星期三", symbol: "leaf", hue: .green
        ),
    ]
}

/// Only iOS. `iosChanging` draws the row again every 0.1 s while one is moved, as a row of ours does when it has found
/// something, and `iosHeight` makes it higher and lower as well.
private struct RowOfIOS: View {
    let message: DragMessage
    let kind: String
    @State private var tick = 0

    var body: some View {
        let isOdd = tick % 2 == 1
        Label {
            VStack(alignment: .leading) {
                HStack {
                    Text(message.id)
                    Spacer()
                    Text(message.time).foregroundStyle(.secondary).opacity(isOdd && kind == "iosChanging" ? 0.9 : 1)
                }
                Text(message.text).font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.bottom, isOdd && kind == "iosHeight" ? 4 : 0)
        } icon: {
            Image(systemName: message.symbol)
        }
        .task {
            guard kind != "ios" else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.1))
                if DragTrial.isMoving { tick += 1 } else if tick % 2 == 1 { tick += 1 }
            }
        }
    }
}
