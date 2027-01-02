import AppDesignSystem
import SwiftUI
import UIKit

// 「一列的排法」: two pages to look at, and the pages that RowsTests measures.

struct RowMessage: Identifiable {
    let id: String
    let text: String
    var time: String?
    var isUnread = false
    var symbol = "moon.stars"
    var hue = Hue.indigo

    static let all = [
        RowMessage(
            id: "星空觀察社", text: "星期六的雲很多，我們想改到星期一晚上再看一次月亮，還望遠鏡的時候會一起把腳架擦乾淨。",
            time: SampleData.time(9, 12), isUnread: true
        ),
        RowMessage(id: "週末木工班", text: "充電電鑽還了", time: SampleData.day(-1), symbol: "hammer", hue: .amber),
        RowMessage(
            id: "屋頂菜園", text: "番茄苗放在屋頂的棚子裡，記得先澆水，星期三下午再一起把架子搭起來。",
            time: SampleData.day(-6), symbol: "leaf", hue: .green
        ),
    ]
}

/// Short words, and words that are too long for the middle: a name with a note, and a name alone. The next page has all
/// of them.
struct CutRows: View {
    static let words = "把三腳架、望遠鏡和兩盞露營燈都放回攝影棚的櫃子裡，再把鑰匙拿到東館櫃台，也要記得關燈和鎖門"

    var body: some View {
        NavigationStack {
            List {
                row("星空觀察社", "圖書室，每個月兩次")
                row(Self.words, Self.words)
                row(Self.words, nil)
            }
            .navigationDestination(for: String.self) { words in List { Text(words) } }
        }
    }

    private func row(_ name: String, _ note: String?) -> some View {
        NavigationLink(value: name) {
            ItemRow(name, subtitle: note) { Avatar(.symbol("moon.stars", hue: .indigo), shape: .thing) }
        }
    }
}

/// A time beside the name and text below it: every row begins at the top by itself. With the button they are edited.
struct RowsFromTop: View {
    var direction = LayoutDirection.leftToRight
    /// `nil` for rows that can only be deleted.
    var chosen: Binding<Set<String>>?

    @State private var messages = RowMessage.all
    @State private var undos: [Undo] = []

    var body: some View {
        NavigationStack {
            Group {
                if let chosen {
                    List(selection: chosen) { rows }
                } else {
                    List { rows }
                }
            }
            .navigationTitle("訊息")
            .undoButton($undos) { EditListButton() }
        }
        .environment(\.layoutDirection, direction)
    }

    private var rows: some View {
        ForEach(messages) { message in
            NavigationLink {
                Text(message.text)
            } label: {
                ItemRow(message.id, subtitle: message.text, value: message.time, isUnread: message.isUnread) {
                    Avatar(.symbol(message.symbol, hue: message.hue), shape: .thing)
                }
            }
        }
        .onMove { messages.move(fromOffsets: $0, toOffset: $1) }
        .onDelete(perform: delete)
    }

    /// Nobody is asked, because it can be taken back: Alert.spec.md. The rows that were moved meanwhile stay where they
    /// are.
    private func delete(_ places: IndexSet) {
        let gone = places.map { (place: $0, message: messages[$0]) }
        messages.remove(atOffsets: places)
        undos.append(Undo("刪除") {
            withAnimation {
                for one in gone { messages.insert(one.message, at: min(one.place, messages.count)) }
            }
        })
    }
}

struct EditedRows: View {
    @State private var chosen: Set<String> = []

    var body: some View { RowsFromTop(chosen: $chosen) }
}

/// Other things that can stand in a row: long names, a button, a small symbol, no picture.
struct RowKinds: View {
    private let name = "把投影機、兩條延長線和三顆電池放回活動中心的櫃子裡，再拍一張照片"

    var body: some View {
        List {
            NavigationLink {
            } label: {
                ItemRow(name) { Avatar(.symbol("bell"), shape: .thing, size: .inline) }
            }
            ItemRow(name) {
                Avatar(.symbol("hammer", hue: .amber), shape: .thing)
            } trailing: {
                Button("回覆") {}
            }
            ItemRow("望遠鏡", subtitle: name, trailing: { Button("延長") {} })
            ItemRow("三腳架", subtitle: name) {
                Photo(nil, url: Painting.garden.file(), aspectRatio: 1).frame(width: 64)
            }
        }
        .rows(.fromTop)
    }
}

/// The same row four times: as it is, further in as a reply is, further in with an arrow, and beside a switch of iOS.
struct RowsFurtherIn: View {
    private let indent: CGFloat = 60

    var body: some View {
        List {
            row
            row.padding(.leading, indent)
            NavigationLink {
            } label: {
                row.padding(.leading, indent)
            }
            Toggle(isOn: .constant(true)) { row }
        }
        .rows(.fromTop)
    }

    private var row: some View {
        ItemRow("屋頂菜園", subtitle: RowMessage.all[2].text, value: SampleData.day(-6)) {
            Avatar(.symbol("leaf"), shape: .thing)
        }
    }
}

/// Short texts, so that all of it is on one screen with the largest text.
struct LargestRows: View {
    var body: some View {
        List {
            NavigationLink {
            } label: {
                ItemRow("屋頂菜園", subtitle: "澆水", value: SampleData.time(9, 12)) {
                    Avatar(.symbol("leaf"), shape: .thing)
                }
            }
            ItemRow("望遠鏡") { Avatar(.symbol("bell"), shape: .thing, size: .inline) }
            ItemRow("三腳架") { Photo(nil, url: Painting.garden.file(), aspectRatio: 1).frame(width: 64) }
        }
        .rows(.fromTop)
    }
}

/// Every row of iOS and below it the same of ours. The button makes the text larger.
struct RowsLikeIOS: View {
    @State private var size = DynamicTypeSize.large

    var body: some View {
        NavigationStack {
            List {
                pair("三腳架", note: "攝影棚", picture: "leaf")
                pair("露營燈", picture: "lightbulb")
                pair("望遠鏡", note: "圖書室")
                pair("投影機")
            }
            .dynamicTypeSize(size)
            .toolbar {
                Button("換字級", systemImage: "textformat.size") { size = size == .large ? .xxxLarge : size == .xxxLarge ? .small : .large }
            }
        }
    }

    @ViewBuilder
    private func pair(_ name: String, note: String? = nil, picture: String? = nil) -> some View {
        RowOfIOS(name: name, note: note, hasPicture: picture != nil).listRowInsets(EdgeInsets())
        if let picture {
            ItemRow(name, subtitle: note) { Avatar(.symbol(picture), shape: .thing) }
        } else if note != nil {
            ItemRow(name, subtitle: note)
        } else {
            ItemRow(name)
        }
    }
}

/// The content of a cell as iOS lays it out, with a picture of 45 that grows with the text as `Avatar` does.
private struct RowOfIOS: UIViewRepresentable {
    let name: String
    let note: String?
    let hasPicture: Bool
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 45

    func makeUIView(context: Context) -> UIListContentView {
        UIListContentView(configuration: configuration)
    }

    func updateUIView(_ view: UIListContentView, context: Context) { view.configuration = configuration }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIListContentView, context: Context) -> CGSize? {
        uiView.systemLayoutSizeFitting(
            CGSize(width: proposal.width ?? 300, height: 0), withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
    }

    private var configuration: UIListContentConfiguration {
        var configuration = UIListContentConfiguration.cell()
        configuration.text = name
        configuration.secondaryText = note
        guard hasPicture else { return configuration }
        configuration.image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            UIColor.tertiarySystemFill.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        }
        return configuration
    }
}

/// The first row with a time is the 20th, and one gets its note later. `RowsTests` reads where the arrows have been.
struct LateRows: View {
    @State private var note: String?
    @State private var log = "-"

    var body: some View {
        NavigationStack {
            List(1..<31) { number in
                NavigationLink {
                    Text("第\(number)件")
                } label: {
                    ItemRow(
                        "第\(number)件", subtitle: number == 3 ? note : "活動中心",
                        value: number >= 20 ? SampleData.time(9, 12) : nil
                    ) {
                        Avatar(.symbol("shippingbox"), shape: .thing)
                    }
                }
            }
            .toolbar {
                Button("說明來了", systemImage: "text.append") { note = "下午才有人在櫃台，要先打電話" }
                Button("量", systemImage: "ruler") { log = ArrowPlaces.shared.text }
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Text(log).font(.caption2).accessibilityIdentifier("arrow-places")
                    // Without the day of the examples.
                    Midnight().environment(\.self, EnvironmentValues())
                }
            }
        }
        .onAppear { ArrowPlaces.shared.start() }
    }
}

/// What the components take for now. A tap is midnight.
private struct Midnight: View {
    @Environment(\.today) private var today

    var body: some View {
        Button(today.formatted(date: .omitted, time: .standard)) {
            NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        }
        .accessibilityIdentifier("midnight")
    }
}

/// How far below the top of its row every arrow of iOS stands, looked at in every frame.
@MainActor
private final class ArrowPlaces: NSObject {
    static let shared = ArrowPlaces()

    private var clock: CADisplayLink?
    private var places: [Int: Set<Int>] = [:]

    var text: String {
        places.sorted { $0.key < $1.key }.map { row, places in
            "\(row + 1):" + places.sorted().map { "\($0)" }.joined(separator: ",")
        }.joined(separator: " ")
    }

    func start() {
        places = [:]
        guard clock == nil else { return }
        let clock = CADisplayLink(target: self, selector: #selector(readPlaces))
        clock.add(to: .main, forMode: .common)
        self.clock = clock
    }

    @objc private func readPlaces() {
        for scene in UIApplication.shared.connectedScenes { (scene as? UIWindowScene)?.windows.forEach(look) }
    }

    private func look(in view: UIView) {
        guard let list = view as? UICollectionView else { return view.subviews.forEach(look) }
        for cell in list.visibleCells {
            guard let row = list.indexPath(for: cell)?.item,
                let arrow = arrow(in: cell.contentView.layer)
            else { continue }
            let middle = arrow.convert(CGPoint(x: 0, y: arrow.bounds.midY), to: cell.layer).y
            places[row, default: []].insert(Int((middle * 10).rounded()))
        }
    }

    /// The only narrow picture in the content of a row.
    private func arrow(in layer: CALayer) -> CALayer? {
        let isArrow = layer.contents != nil && (5..<10).contains(layer.bounds.width) && layer.bounds.height > 10
        return isArrow ? layer : (layer.sublayers ?? []).lazy.compactMap(arrow).first
    }
}
