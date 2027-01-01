import AppDesignSystem
import SpecRecorder
import SwiftUI

enum ButtonExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "levels": ButtonLevels()
        case "glass": GlassButtons()
        case "page": PageOfOneThing()
        case "states": ButtonStates()
        case "working": SpinnerPage(isSystem: false)
        case "working-ios": SpinnerPage(isSystem: true)
        case "icons": IconButtons()
        case "target": TargetOfButton()
        default: MissingExample(id: id)
        }
    }
}

private let workshop = URL(string: "https://example.com/workshops/stool")!

private struct ButtonLevels: View {
    @State private var asks = false

    var body: some View {
        List {
            Section {
                ItemRow("木工入門：做一張小板凳", subtitle: "\(SampleData.day(6))，木工坊")
                ViewThatFits(in: .horizontal) {
                    HStack { actions }
                    VStack(alignment: .leading) { actions }
                }
            }
            Section {
                Button("加入行事曆", systemImage: "calendar.badge.plus") {}
                ShareLink(item: workshop)
            }
            Section {
                Button(role: .destructive) { asks = true } label: {
                    // As wide as the row, so that the question stands above the row and not at the words.
                    Text("刪除報名草稿").frame(maxWidth: .infinity, alignment: .leading)
                }
                .confirmationDialog("要刪除報名草稿嗎？", isPresented: $asks, titleVisibility: .visible) {
                    Button("刪除草稿", role: .destructive) {}
                }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button("報名") {}
            .buttonStyle(.borderedProminent)
        Button("加入喜好項目") {}
            .buttonStyle(.bordered)
        Button("看課程大綱") {}
            .touchTarget()
    }
}

private struct GlassButtons: View {
    private let columns = [GridItem(.adaptive(minimum: 150))]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns) {
                    ForEach(Painting.allCases) { Photo($0.description, url: $0.file(), aspectRatio: 1) }
                }
                .pageMargins()
            }
            .navigationTitle("工作坊作品")
            .toolbar {
                ToolbarItemGroup {
                    ShareLink(item: workshop)
                    Button("加入喜好項目", systemImage: "star") {}
                }
            }
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    Button("過濾條件", systemImage: "line.3.horizontal.decrease") {}
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("上傳作品", systemImage: "plus") {}
                        .buttonStyle(.glassProminent)
                }
            }
        }
    }
}

private struct PageOfOneThing: View {
    var body: some View {
        NavigationStack {
            List {
                ItemHeader("木工入門", subtitle: "週末木工班") {
                    Avatar(.symbol("hammer", hue: .amber), shape: .thing, size: .header)
                } actions: {
                    Button("報名") {}.buttonStyle(.borderedProminent)
                }
                Section { Text("一個下午做出一張可以帶回家的小板凳。不用經驗，材料和工具都由中心準備。") }
                Section("時間地點") {
                    LabeledContent {
                        Text(SampleData.day(6, .long))
                    } label: {
                        Label("日期", systemImage: "calendar")
                    }
                    LabeledContent {
                        Text(SampleData.hours(14, 17))
                    } label: {
                        Label("時間", systemImage: "clock")
                    }
                    LabeledContent {
                        Text("木工坊")
                    } label: {
                        Label("地點", systemImage: "mappin.and.ellipse")
                    }
                    LabeledContent {
                        Text("免費")
                    } label: {
                        Label("費用", systemImage: "ticket")
                    }
                }
                Section("帶領的人") {
                    ForEach(SampleData.people) { person in
                        ItemRow(person.name, subtitle: person.team) { Avatar(.image(person.face, name: person.name)) }
                    }
                }
                Section("要帶什麼") {
                    Text("包住腳趾的鞋子")
                    Text("不怕弄髒的衣服")
                    Text("水壺")
                }
            }
            .navigationTitle("木工入門")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Only words, because not everybody knows a symbol for it: 「Consider using text when a short label
                // communicates more clearly than an icon」, https://developer.apple.com/design/human-interface-guidelines/buttons
                ToolbarItem { Button("問問題") {} }
            }
        }
    }
}

private struct ButtonStates: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading) {
                    Button("送出中⋯", isWorking: true) {}
                        .buttonStyle(.borderedProminent)
                        .disabled(true)
                        .spec(
                            "Button", label: "送出中⋯",
                            usage: "Button(\"送出中⋯\", isWorking: isSending) { … }.disabled(isSending)"
                        )
                    Button("更新中⋯", systemImage: "arrow.clockwise", isWorking: true) {}
                        .buttonStyle(.bordered)
                        // In a list the end of the text would be cut: iosfaults-small-button.
                        .labelStyle(.titleAndIcon)
                        .spec(
                            "Button", label: "更新中⋯",
                            usage: "Button(\"更新中⋯\", systemImage: \"arrow.clockwise\", isWorking: isUpdating) { … }"
                        )
                }
            } header: {
                Text("處理中")
            } footer: {
                Text("送出兩次會多一筆，所以先不能按。更新兩次沒有關係。")
            }
            Section {
                VStack(alignment: .leading) {
                    Button("報名") {}
                        .buttonStyle(.borderedProminent)
                    Button("加入喜好項目") {}
                        .buttonStyle(.bordered)
                }
                .disabled(true)
            } header: {
                Text("現在不能按")
            } footer: {
                Text("\(SampleData.day(2))開始報名。")
            }
        }
    }
}

private struct IconButtons: View {
    @State private var isSaved = true

    var body: some View {
        List {
            Section("在內容裡") {
                ItemRow("屋頂菜園開放日", subtitle: SampleData.day(12))
                // In a row of their own: a row with text is read as one thing, and has one control at most.
                HStack {
                    ShareLink(item: workshop)
                    Toggle("喜好項目", systemImage: isSaved ? "star.fill" : "star", isOn: $isSaved)
                        .toggleStyle(.button)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                // The regular one is 34 high, and “a button needs a hit region of at least 44x44 pt” (Buttons).
                .controlSize(.large)
                .labelStyle(.iconOnly)
            }
            Section("在工具列") {
                Text("放進工具列時只寫名稱和圖示，圓形和玻璃由系統加上。")
            }
        }
        .toolbar {
            ToolbarItem { ShareLink(item: workshop) }
            MoreMenu {
                Button("複製", systemImage: "plus.square.on.square") {}
            }
        }
    }
}

/// The button of iOS on the left and the same one with `touchTarget()` on the right, in three places. Nothing below the
/// right one may stand anywhere else.
private struct TargetOfButton: View {
    var body: some View {
        ScrollView {
            HStack(spacing: 0) {
                places(for: Button("借出") {}.buttonStyle(.borderless))
                places(for: Button("借出") {}.touchTarget())
            }
        }
    }

    private func places(for button: some View) -> some View {
        VStack {
            ContentUnavailableView {
                Text("沒有器材")
            } description: {
                Text("說明")
            } actions: {
                button
                Text("整頁的下面")
            }
            .fixedSize(horizontal: false, vertical: true)
            button
            Text("頁面的下面")
            List {
                button
                Text("清單的下面")
            }
            .frame(height: 600)
        }
        .frame(maxWidth: .infinity)
    }
}
