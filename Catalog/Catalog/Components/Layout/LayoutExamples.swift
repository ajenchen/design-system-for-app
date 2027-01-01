import AppDesignSystem
import SpecRecorder
import SwiftUI
import UIKit

enum LayoutExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "margins": FirstCard(kind: 3)
        case "columns": TrialArrangement(kind: 1)
        case "gaps": Gaps()
        case "arrangement": TrialArrangement(kind: 2)
        case "arrangement-ios": ArrangementOfIOS()
        case "arrangement-older": TrialArrangement(kind: 3)
        case "rows-centered": CentredRows()
        case "rows-top": RowsFromTop()
        default: measured(id)
        }
    }

    /// What iOS draws alone and the same of ours. Layout.measures.json compares them.
    @ViewBuilder
    private static func measured(_ id: String) -> some View {
        switch id {
        case "rows-ios": RowsOfIOS()
        case "rows-library": RowsOfLibrary()
        case "bottom-ios": FirstCard(kind: 1)
        case "bottom-library": TrialArrangement(kind: 4)
        case "field-in-tabs": TrialArrangement(kind: 5)
        case "margins-ios": FirstCard(kind: 2)
        case "rows-sidebar-ios": SidebarOfIOS()
        case "rows-sidebar": FirstCard(kind: 4)
        case "layers-behind": Layers(kind: .behind)
        case "layers-around": Layers(kind: .around)
        case "layers-touch": Layers(kind: .touch)
        case "card-margins": CardMarginsPage()
        default: rows(id)
        }
    }

    /// RowsTests looks at these.
    @ViewBuilder
    private static func rows(_ id: String) -> some View {
        switch id {
        case "rows-like-ios": RowsLikeIOS()
        case "rows-cut": CutRows()
        case "rows-short": NativeRows(isLong: false).rows(.fromTop)
        case "rows-short-ios": NativeRows(isLong: false)
        case "rows-long": NativeRows(isLong: true).rows(.fromTop)
        case "rows-kinds": RowKinds()
        case "rows-further-in": RowsFurtherIn()
        case "rows-top-rtl": RowsFromTop(direction: .rightToLeft)
        case "rows-edit": EditedRows()
        case "rows-largest": LargestRows()
        case "rows-late": LateRows()
        case "rows-swipe": NativeRowActions().rows(.fromTop)
        case "rows-swipe-ios": NativeRowActions()
        default: MissingExample(id: id)
        }
    }
}

/// A page without a list: the text and the box begin where a list would, and the row of pictures scrolls to the edge.
private struct Margins: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                Text("最近借過").pageMargins()
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(SampleData.equipment) { item in
                            Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing, size: .header, label: item.name)
                        }
                    }
                }
                .pageMargins(for: .scrollContent)
                GroupBox("這個月") {
                    LabeledContent("借用", value: "4次")
                    LabeledContent("準時歸還", value: "4次")
                }
                .pageMargins()
            }
            .scenePadding(.vertical)
        }
        .overlay { MarginGuides() }
    }
}

/// Every column has its own margins.
private struct Columns: View {
    @State private var selection = SampleData.places.first?.id
    /// On an iPhone the page of the place has more to measure than the list before it.
    @State private var column = NavigationSplitViewColumn.detail
    @State private var status = LoanStatus.available

    private var place: Place? { SampleData.places.first { $0.id == selection } }
    private var items: [Equipment] { SampleData.equipment.filter { $0.place.id == selection && $0.status == status } }

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            List(SampleData.places, selection: $selection) { place in
                ItemRow(place.name, subtitle: place.hours)
            }
            .overlay { MarginGuides() }
            .navigationTitle("場地")
        } detail: {
            List {
                Section("這裡的器材") {
                    ForEach(items) { EquipmentRow(item: $0) }
                    if items.isEmpty { ContentStateRow(.empty("這裡沒有\(status.rawValue)的器材")) }
                }
                Section("場地") {
                    LabeledContent("開放時間", value: place?.hours ?? "未設定")
                }
            }
            .segmentedBar {
                Picker("狀態", selection: $status) {
                    ForEach(LoanStatus.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .overlay { MarginGuides() }
            .navigationTitle(place?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Lines where the margins of the page are.
struct MarginGuides: View {
    var body: some View {
        HStack(spacing: 0) {
            guide("左邊")
            Spacer(minLength: 0)
            guide("右邊")
        }
        .pageMargins()
        .allowsHitTesting(false)
    }

    private func guide(_ side: String) -> some View {
        Rectangle()
            .fill(Color.accentColor)
            .frame(width: 1)
            .spec("Guide", label: side, usage: ".pageMargins()")
    }
}

private struct Gaps: View {
    /// Where the library asks for them as well.
    private let system = UIListContentConfiguration.cell()

    var body: some View {
        List {
            distance(system.imageToTextPadding, "圖或符號，到旁邊的字") { length in
                // With the distance drawn between them, as wide as iOS has it: `testCentredRowsAreThoseOfIOS`.
                HStack(spacing: 0) {
                    Avatar(.symbol("binoculars", hue: .blue), shape: .thing)
                    gap(length, .horizontal)
                    Text("天文望遠鏡")
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            distance(system.textToSecondaryTextVerticalPadding, "名稱，到下面小一號的一行") { length in
                VStack(alignment: .leading, spacing: 0) {
                    Text("三腳架")
                    gap(length, .vertical)
                    Text("攝影棚").font(.subheadline).foregroundStyle(Color(.secondaryLabel))
                }
                .fixedSize()
            }
            distance(system.textToSecondaryTextHorizontalPadding, "名稱，到旁邊的值") { length in
                // With the distance drawn between them, as wide as iOS has it: `testCentredRowsAreThoseOfIOS`.
                HStack(spacing: 0) {
                    Text("三腳架")
                    gap(length, .horizontal)
                    Text("9:12").font(.subheadline).foregroundStyle(Color(.secondaryLabel))
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func distance(
        _ length: CGFloat, _ use: String, @ViewBuilder sample: (CGFloat) -> some View
    ) -> some View {
        Section {
            LabeledContent {
                Text(length.formatted()).monospacedDigit()
            } label: {
                sample(length)
            }
        } footer: {
            Text(use)
        }
    }

    /// Shows a distance without hiding what is around it.
    private func gap(_ length: CGFloat, _ axis: Axis) -> some View {
        Color.accentColor.opacity(0.35)
            .frame(width: axis == .horizontal ? length : nil, height: axis == .vertical ? length : nil)
            .spec("Gap", label: length.formatted(), tokens: [.spacing(length.formatted(), length)])
    }
}

private struct LessonPicture: View {
    var body: some View {
        Image(systemName: "binoculars")
            .font(.system(.largeTitle, weight: .light))
            .imageScale(.large)
            .foregroundStyle(Hue.indigo.subtleForeground.color)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Hue.indigo.subtleBackground.color)
            .accessibilityLabel("架好的望遠鏡")
    }
}

/// How iOS alone divides the room.
private struct ArrangementOfIOS: View {
    var body: some View {
        if #available(iOS 27.1, *) {
            ArrangementView {
                LessonPicture()
            } secondary: {
                List { Text("把三腳架打開，放在平坦的地方。") }
            }
            .arrangementViewStyle(.split)
        }
    }
}

/// A picture and the text that goes with it. Neither scrolls away when the other one is used.
private struct LessonArrangement: View {
    /// What iOS 26.0 to 27.0 shows.
    var isOlder = false
    private let steps = [
        "把三腳架打開，放在平坦的地方。", "望遠鏡扣上接座，聽到一聲才放手。", "先用低倍的目鏡找到月亮。", "轉動調焦輪，看清楚坑洞的邊。",
    ]

    var body: some View {
        if #available(iOS 27.1, *), !isOlder {
            ArrangementView { picture } secondary: { text }
                .arrangementViewStyle(.split)
        } else {
            GeometryReader { proxy in
                let layout = proxy.size.width > proxy.size.height
                    ? AnyLayout(HStackLayout(spacing: 0))
                    : AnyLayout(VStackLayout(spacing: 0))
                layout {
                    picture
                    text
                }
            }
        }
    }

    private var picture: some View {
        LessonPicture().spec("Primary", label: "圖片", usage: "ArrangementView { … }")
    }

    private var text: some View {
        List {
            Section("架設望遠鏡") {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    Label {
                        Text(step)
                    } icon: {
                        Image(systemName: "\(index + 1).circle")
                    }
                }
            }
        }
        // iOS puts the cards too near to the picture: iosfaults-list-beside-picture.
        .columnMargins()
        .spec("Secondary", label: "步驟", usage: "secondary: { … }")
    }
}

/// A trial: which way of writing it keeps both parts where an iPhone is held sideways.
private struct TrialArrangement: View {
    let kind: Int
    @State private var size = CGSize.zero

    var body: some View {
        content.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
    }

    @ViewBuilder private var content: some View {
        if #available(iOS 27.1, *) {
            switch kind {
            case 1: ArrangementView { LessonPicture() } secondary: { text }
            case 2: ArrangementView { LessonPicture() } secondary: { text }.arrangementViewStyle(.split.axes(.horizontal))
            case 3:
                ArrangementView { LessonPicture() } secondary: { text.splitArrangementLayoutRatio(0.5) }
                    .arrangementViewStyle(.split)
            case 4:
                ArrangementView { LessonPicture() } secondary: {
                    text.splitArrangementLayoutSize(minWidth: 200, minHeight: 200)
                }
                .arrangementViewStyle(.split)
            default: ArrangementView { LessonPicture() } secondary: { text }.arrangementViewStyle(.overlay)
            }
        }
    }

    private var text: some View { List { Text("第\(kind)種") } }
}

/// A trial: what puts the first card lower. Only iOS, except that 3 has our margins at the sides.
private struct FirstCard: View {
    let kind: Int
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            switch kind {
            case 1: List { Text("投影機") }.safeAreaBar(edge: .bottom) { field }
            case 2: List { Text("投影機") }.safeAreaInset(edge: .bottom) { field }
            case 3: List { Text("投影機") }.columnMargins()
            default: List { Text("投影機") }
            }
        }
    }

    private var field: some View {
        TextField("留言", text: $draft).textFieldStyle(.roundedBorder).padding()
    }
}
