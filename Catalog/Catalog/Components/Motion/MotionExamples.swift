import AppDesignSystem
import SpecRecorder
import SwiftUI

enum MotionExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "when": WhatMoves()
        case "haptics": Haptics()
        default: MissingExample(id: id)
        }
    }
}

/// Every row is a button that plays its own animation.
private struct WhatMoves: View {
    @State private var isSaved = false
    @State private var seats = 8
    @State private var isReady = false
    @State private var isQueued = false

    var body: some View {
        List {
            Section {
                Button { withAnimation { isSaved.toggle() } } label: {
                    row("符號換樣子", ".contentTransition(.symbolEffect(.replace))") {
                        Image(systemName: isSaved ? "star.fill" : "star")
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                Button { withAnimation { seats = seats == 0 ? 8 : seats - 1 } } label: {
                    row("數字變了", ".contentTransition(.numericText())") {
                        Text(seats, format: .number)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(seats)))
                    }
                }
                Button { withAnimation { isReady.toggle() } } label: {
                    row("一塊內容換成另一塊", "withAnimation { … }") {
                        ZStack {
                            if isReady {
                                Avatar(.symbol("binoculars", hue: .blue), shape: .thing, size: .inline)
                            } else {
                                ProgressView()
                            }
                        }
                    }
                }
            } header: {
                Text("點一下看怎麼動")
            }
            Section {
                Button { withAnimation { isQueued.toggle() } } label: {
                    row("列加進來、拿掉", "withAnimation { … }") {
                        Image(systemName: isQueued ? "minus.circle" : "plus")
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                if isQueued { ItemRow("天文望遠鏡", subtitle: "候補第2位") }
            } footer: {
                Text("換頁、面板、選單和開關由iOS動，不必寫。")
            }
        }
    }

    private func row<Specimen: View>(
        _ title: String, _ code: String, @ViewBuilder specimen: () -> Specimen
    ) -> some View {
        ItemRow(title, subtitle: code, trailing: specimen)
    }
}

private struct Haptics: View {
    private struct Kind: Identifiable {
        let id: String
        let when: String
        let feedback: SensoryFeedback
    }

    private let kinds = [
        Kind(id: ".selection", when: "選到的值變了", feedback: .selection),
        Kind(id: ".success", when: "一件事做完了", feedback: .success),
        Kind(id: ".warning", when: "有要注意的事", feedback: .warning),
        Kind(id: ".error", when: "出錯了", feedback: .error),
        Kind(id: ".alignment", when: "拖著的東西對齊了", feedback: .alignment),
        Kind(id: ".impact", when: "東西碰在一起", feedback: .impact),
    ]

    @State private var played: String?
    @State private var count = 0

    var body: some View {
        List {
            Section("在iPhone上點一下") {
                ForEach(kinds) { kind in
                    Button {
                        played = kind.id
                        count += 1
                    } label: {
                        ItemRow(kind.when, subtitle: kind.id)
                    }
                }
            }
            Section("本來就會震，不再加") {
                Text("開關")
                Text("滑桿")
                Text("滾輪選單")
            }
        }
        .sensoryFeedback(trigger: count) { _, _ in kinds.first { $0.id == played }?.feedback }
    }
}
