import AppDesignSystem
import SpecRecorder
import SwiftUI

enum IconExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "actions": SymbolList(groups: actions)
        case "more-actions": SymbolList(groups: moreActions)
        case "others": SymbolList(groups: others)
        case "things": SymbolList(groups: things)
        case "situations": SymbolList(groups: situations)
        case "with-text": SymbolsWithText()
        case "colour": SymbolColors()
        case "mirrored": MirroredSymbols()
        default: MissingExample(id: id)
        }
    }

    // The symbols of the tables in Icon.spec.md, in the same order, as many on a page as one can see at once.
    private static let actions = [
        SymbolGroup("Apple的標準圖示", [
            ("新增", "plus"), ("重新命名", "pencil"), ("完成、儲存", "checkmark"), ("取消、關閉", "xmark"),
            ("刪除", "trash"), ("還原", "arrow.uturn.backward"), ("拷貝", "document.on.document"),
            ("複製", "plus.square.on.square"), ("搜尋", "magnifyingglass"), ("過濾條件", "line.3.horizontal.decrease"),
            ("選取", "checkmark.circle"), ("更多", "ellipsis"),
        ]),
    ]

    private static let moreActions = [
        SymbolGroup("Apple的標準圖示", [
            ("搬移、檔案夾", "folder"), ("列印", "printer"), ("分享、輸出", "square.and.arrow.up"), ("日期", "calendar"),
        ]),
        SymbolGroup("iOS的旁白唸的就是這個意思", [
            ("喜好項目", "star"), ("移除喜好項目", "star.slash"), ("通知", "bell"), ("關閉通知", "bell.slash"),
            ("回覆", "arrowshape.turn.up.left"), ("帳號", "person.crop.circle"), ("連結", "link"),
            ("項目符號列表", "list.bullet"), ("標示為已讀", "envelope.open"),
        ]),
    ]

    private static let others = [
        SymbolGroup("動作", [
            ("編輯", "pencil"), ("移除", "minus.circle"), ("清掉、拿掉", "xmark.circle.fill"),
            ("重新整理、再試一次", "arrow.clockwise"),
            ("回報問題", "exclamationmark.bubble"), ("傳送", "arrow.up"), ("拍照", "camera"),
            ("加入行事曆、預約", "calendar.badge.plus"), ("加人、指派", "person.badge.plus"), ("播放", "play.fill"),
            ("暫停", "pause.fill"),
        ]),
    ]

    private static let things = [
        SymbolGroup("東西和人", [
            ("一個人", "person"), ("很多人", "person.2"), ("候補", "person.badge.clock"), ("時間、紀錄", "clock"),
            ("地點", "mappin.and.ellipse"), ("設定", "gearshape"), ("照片", "photo"), ("照片圖庫", "photo.on.rectangle"),
            ("電子郵件", "envelope"), ("訊息", "message"), ("留言", "text.bubble"), ("有新的通知", "bell.badge"),
        ]),
    ]

    private static let situations = [
        SymbolGroup("情況", [
            ("重要", "exclamationmark"), ("評分", "star.fill"), ("還沒開始", "circle.dashed"),
            ("沒有可以選的", "tray"), ("離線", "wifi.slash"), ("沒有權限", "lock"),
            ("無法載入", "exclamationmark.triangle"), ("找不到", "questionmark.square.dashed"),
        ]),
        SymbolGroup("狀態", [
            ("知道一下", "info.circle", ColorToken.info), ("成功", "checkmark.circle", .success),
            ("注意", "exclamationmark.triangle", .warning), ("錯誤", "exclamationmark.circle", .error),
        ]),
    ]
}

private struct SymbolGroup {
    struct Entry {
        let meaning: String
        let symbol: String
        let color: ColorToken?
    }

    let title: String
    let entries: [Entry]

    init(_ title: String, _ entries: [(String, String)]) {
        self.title = title
        self.entries = entries.map { Entry(meaning: $0.0, symbol: $0.1, color: nil) }
    }

    init(_ title: String, _ entries: [(String, String, ColorToken)]) {
        self.title = title
        self.entries = entries.map { Entry(meaning: $0.0, symbol: $0.1, color: $0.2) }
    }
}

private struct SymbolList: View {
    let groups: [SymbolGroup]

    var body: some View {
        List(groups, id: \.title) { group in
            Section(group.title) {
                ForEach(group.entries, id: \.meaning) { entry in
                    row(entry).spec("Image", label: entry.meaning, usage: "Image(systemName: \"\(entry.symbol)\")")
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ entry: SymbolGroup.Entry) -> some View {
        if let color = entry.color {
            Label {
                Text(entry.meaning)
            } icon: {
                Image(systemName: entry.symbol).foregroundStyle(color.color)
            }
        } else {
            Label(entry.meaning, systemImage: entry.symbol)
        }
    }
}

private struct SymbolsWithText: View {
    @State private var isSaved = true

    var body: some View {
        List {
            Section {
                ForEach([Font.headline, .body, .footnote], id: \.self) { font in
                    Label("東館櫃台", systemImage: "mappin.and.ellipse").font(font)
                }
            } header: {
                Text("大小和粗細跟著文字")
            } footer: {
                Text("只寫Label，不用另外給圖示大小。")
            }
            Section {
                Label("跟文字排在一起", systemImage: "star")
                Label {
                    Text("狀態")
                } icon: {
                    Image(systemName: "checkmark.circle").foregroundStyle(ColorToken.success.color)
                }
            } header: {
                Text("外框，或實心")
            } footer: {
                Text("平常用外框，自己一列的狀態也是。灰色的字前面、有顏色的狀態符號，和已經開啟的開關用實心，例如右上角的喜好項目。分頁列和滑動按鈕會自己換成實心。")
            }
            Section("只有圖示") {
                Text("右上角的喜好項目、分享和更多，每個人都認得，所以不放文字。旁白還是會讀出名稱。")
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Toggle("喜好項目", systemImage: isSaved ? "star.fill" : "star", isOn: $isSaved)
                Button("分享", systemImage: "square.and.arrow.up") {}
            }
            MoreMenu {
                Button("複製", systemImage: "plus.square.on.square") {}
            }
        }
    }
}

private struct SymbolColors: View {
    var body: some View {
        List {
            Section("清單裡是主色") {
                Label(SampleData.hours(14, 17), systemImage: "clock")
                Button("加入行事曆", systemImage: "calendar.badge.plus") {}
            }
            Section("寫在文字裡，跟文字同色") {
                Text("\(Image(systemName: "mappin.and.ellipse")) 圖書室 · 一樓").accessibilityLabel("圖書室 · 一樓")
            }
            Section("狀態用狀態色") {
                Label {
                    Text("已經歸還")
                } icon: {
                    Image(systemName: "checkmark.circle").foregroundStyle(ColorToken.success.color)
                }
                Label {
                    Text("逾期3天")
                } icon: {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(ColorToken.error.color)
                }
            }
            Section("單獨的大圖示") {
                ContentUnavailableView("離線", systemImage: "wifi.slash")
            }
        }
    }
}

private struct MirroredSymbols: View {
    var body: some View {
        List {
            Section("會跟著語言的方向翻") {
                row("下一個", "chevron.forward")
                row("還原", "arrow.uturn.backward")
                row("項目符號列表", "list.bullet")
                row("往前", "arrow.forward")
            }
            Section("兩邊都一樣") {
                row("完成", "checkmark")
                row("時間", "clock")
                row("搜尋", "magnifyingglass")
                row("播放", "play.fill")
            }
        }
    }

    private func row(_ meaning: String, _ symbol: String) -> some View {
        ItemRow(meaning, trailing: {
            HStack {
                Image(systemName: symbol).environment(\.layoutDirection, .leftToRight)
                Image(systemName: symbol).environment(\.layoutDirection, .rightToLeft)
            }
            .accessibilityHidden(true)
        })
        .spec("Image", label: meaning, usage: "Image(systemName: \"\(symbol)\")")
    }
}
