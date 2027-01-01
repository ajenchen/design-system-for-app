@testable import AppDesignSystem
import SpecRecorder
import SwiftUI

/// Everything of the library that nobody sees and that lies around, behind or over a part of iOS, and above it the same
/// part alone. Not beside it: iOS keeps a list 16 from the edge of the screen and 8 from its neighbour. `LayerTests`
/// compares where everything stands with every size of text, and `npm run ios:not-native` finds what is not here.
/// Rules: 「看不見的東西」 in Layout.spec.md.
struct Layers: View {
    enum Kind { case behind, around, touch }

    let kind: Kind

    /// `nil` is the one of the phone.
    @State private var step: Int?
    @Environment(\.dynamicTypeSize) private var sizeOfPhone

    var body: some View {
        VStack(spacing: 0) {
            Button("下一個字級") { step = (step ?? -1) + 1 }
            ScrollView {
                VStack(spacing: 0) {
                    column(has: false).accessibilityIdentifier("without")
                    column(has: true).accessibilityIdentifier("with")
                }
            }
        }
        .environment(\.dynamicTypeSize, size)
    }

    private var size: DynamicTypeSize {
        step.map { DynamicTypeSize.allCases[$0 % DynamicTypeSize.allCases.count] } ?? sizeOfPhone
    }

    @ViewBuilder private func column(has: Bool) -> some View {
        Group {
            switch kind {
            case .behind: LayersBehind(has: has)
            case .around: LayersAround(has: has)
            case .touch: LayersOfTouch(has: has)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

private extension View {
    @ViewBuilder func with(_ isThere: Bool, _ layer: (Self) -> some View) -> some View {
        if isThere { layer(self) } else { self }
    }

    /// All rows exist at once, and each stands where the ones above it leave it.
    func whole() -> some View { scrollDisabled(true).frame(height: 7000) }
}

/// What asks iOS for something, reports something or says where a touch counts.
private struct LayersBehind: View {
    let has: Bool

    var body: some View {
        let list = List {
            head
            Section { readers }
            Section { reports }
            Section { shapes }
        }
        Group {
            if has {
                list.barAboveList(isPresented: false) { EmptyView() }
                    .replyThread(item: .constant(nil as Int?)) { _ in EmptyView() }
            } else {
                list
            }
        }
        .whole()
    }

    /// It says that its words take the height they need.
    @ViewBuilder private var head: some View {
        if has {
            ItemHeader("器材室", subtitle: "東館一樓")
        } else {
            Section {} header: {
                VStack(alignment: .leading, spacing: RowMetrics.titleToNote) {
                    Text("器材室").font(.title2.weight(.semibold))
                    Text("東館一樓").font(.subheadline).foregroundStyle(Color.secondary)
                }
                .foregroundStyle(Color.primary)
                .listRowInsets([.horizontal, .bottom], 0)
            }
        }
    }

    @ViewBuilder private var readers: some View {
        Label("折疊椅", systemImage: "chair")
            .with(has) { $0.background { RowCellReader(cell: .constant(RowCell())) } }
        Label("露營燈", systemImage: "lamp.desk")
            .with(has) { $0.rowAccessories(at: .rowName) }
        // For VoiceOver a row with one thing in it is as large as the row, and only as large as its words with something
        // behind it that VoiceOver is not told to leave out.
        Label("投影機", systemImage: "videoprojector")
            .with(has) {
                $0.background {
                    SystemReader(read: { $0.window?.bounds.width }, changed: { _ in }).accessibilityHidden(true)
                }
            }
        Label("音響", systemImage: "hifispeaker")
            .with(has) { $0.onFloatingPlaceChange { _ in } }
        Label("帳篷", systemImage: "tent")
            .with(has) {
                $0.background {
                    SheetPull(hasChanges: { false }, title: "", discard: {}, ask: {}).accessibilityHidden(true)
                }
            }
        Label("望遠鏡", systemImage: "binoculars")
            .with(has) { $0.background { ShakeListener(hasUndo: true) { _ in }.accessibilityHidden(true) } }
        TextField("備註", text: .constant("週六下午還回來，少一條電源線"), axis: .vertical)
            .accessibilityLabel("備註")
            .with(has) { $0.staysInSight() }
        TextField("名稱", text: .constant("相機腳架"))
            .accessibilityLabel("名稱")
            .with(has) { $0.clearButton() }
        Label("延長線", systemImage: "powerplug")
            .with(has) { $0.limitNote("最多選5人") }
        Text("長桌")
            .with(has) {
                $0.threadPicture()
                    .withThreadLine(isPale: false)
                    .environment(\.threadLine, ThreadLine(goesUp: true, goesDown: true))
            }
    }

    /// What the recorder of these pictures adds.
    @ViewBuilder private var reports: some View {
        Text("木工坊")
            .with(has) { $0.spec("Text", label: "木工坊", tokens: [.font(.body)]) }
        Text("陶藝坊")
            .with(has) { $0.specContent() }
        Label("攝影棚", systemImage: "camera")
            .with(has) { $0.specRow(placement: "centered", reason: nil, line: .rowName) }
        Label("練團室", systemImage: "guitars")
            .with(has) { $0.specRowPart("name") }
        Text("講堂")
            .with(has) { $0.specSurface() }
        Text("圖書室")
            .with(has) { $0.onGeometryChange(for: CGSize.self) { $0.size } action: { _ in } }
    }

    @ViewBuilder private var shapes: some View {
        Text("白板")
            .with(has) { $0.contentShape(.rect) }
        Text("麥克風")
            .with(has) { $0.contentShape(.interaction, Circle().inset(by: -20)) }
        Text("鐵鎚")
            .with(has) { $0.allowsHitTesting(false) }
    }
}

/// What iOS draws inside something of the library: styles, and layouts for one thing.
private struct LayersAround: View {
    let has: Bool

    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 60
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        List {
            Section { rows("椅", "燈", "鎖", "鐘") }
                .with(has) { $0.rows(.centered) }
            Section { rows("桌", "鍋", "鋸", "尺") }
                .with(has) { $0.rows(.fromTop) }
            Section { styles }
            Section { layouts }
        }
        .whole()
    }

    /// Short enough for one line at every size: a row that stands from the top differs as soon as it has two.
    @ViewBuilder
    private func rows(_ label: String, _ toggle: String, _ value: String, _ two: String) -> some View {
        Label(label, systemImage: "hammer")
        Toggle(toggle, isOn: .constant(true))
        LabeledContent(value, value: "3")
        Text(two)
    }

    @ViewBuilder private var styles: some View {
        Label("傘", systemImage: "umbrella")
            .with(has) { $0.labelStyle(LoneRowLabelStyle()) }
        // At the largest sizes iOS draws the symbol of such a row itself.
        Label {
            Text("筆")
        } icon: {
            Image(systemName: "pencil").with(has && !dynamicTypeSize.isAccessibilitySize) { $0.rowSymbol() }
        }
        Group {
            if has {
                RowStack { Text("畫").rowPart(.name) }.linkArrow(as: .asInList)
            } else {
                Text("畫")
            }
        }
        Button {} label: { Label("剪", systemImage: "scissors") }
            .with(has) { $0.labelStyle(.fadesWhenDisabled) }
        Button {} label: { Label("印", systemImage: "printer") }
            .with(has) { $0.labelStyle(.fadesWhenDisabled) }
            .disabled(true)
        // It is meant to stand where the rows with room for a dot stand, and nothing else.
        Button {} label: { Label("修", systemImage: "wrench") }
            .with(has) { $0.labelStyle(.besideUnread) }
            .with(!has) { $0.padding(.leading, 6) }
        if has {
            Toggle("可借", isOn: .constant(true)).toggleStyle(FilterToggleStyle())
            Toggle("借出", isOn: .constant(false)).toggleStyle(FilterToggleStyle())
            Toggle("週三", isOn: .constant(true)).toggleStyle(.checkmark)
        } else {
            Toggle("可借", isOn: .constant(true)).toggleStyle(.button).buttonStyle(.borderedProminent)
            Toggle("借出", isOn: .constant(false)).toggleStyle(.button).buttonStyle(.bordered)
            Picker("日子", selection: .constant(3)) { Text("週三").tag(3) }.pickerStyle(.inline).labelsHidden()
        }
        // Behind the words here, because it is meant to move what follows it.
        HStack {
            Text("送出")
            if has { ButtonSpinner(line: .body) }
            // With one text alone VoiceOver has the whole row, and only the text with something beside it.
            Spacer()
            Text("現在")
        }
        Text("轉圈下面")
    }

    @ViewBuilder private var layouts: some View {
        let field = TextField("留言", text: .constant("少一條\n電源線"), axis: .vertical).accessibilityLabel("留言")
        let photo = Color.teal.aspectRatio(2, contentMode: .fit)
        if has {
            AsHighAsItsContent { ScrollView { field } }
            WithinSquare(side: side) { photo }
            Text("方框下面")
            OfOneWidth(width: side, lowest: 1) { photo }
            Text("同寬下面")
            BelowPhoto {
                photo
                Text("過期").font(.caption)
            }
            .frame(width: side)
            PhotosInLines { photo.frame(width: side) }
        } else {
            field
            photo.frame(width: side)
            Text("方框下面")
            photo.frame(width: side)
            Text("同寬下面")
            VStack {
                photo
                Text("過期").font(.caption)
            }
            .frame(width: side)
            photo.frame(width: side)
        }
        Text("照片下面")
    }
}

/// What makes the place of a small button larger, in the three places where such a button stands. iOS gives it another
/// font in the first.
private struct LayersOfTouch: View {
    let has: Bool

    @Environment(\.today) private var today

    var body: some View {
        VStack {
            ContentUnavailableView {
                Text("沒有器材")
            } description: {
                Text("說明")
            } actions: {
                textButton("借出")
                Text("整頁下面")
            }
            .fixedSize(horizontal: false, vertical: true)
            textButton("歸還")
            Text("按鈕下面")
            HStack {
                round
                Text("圓鈕旁邊")
            }
            List {
                textButton("預約")
                Text("清單下面")
                LabeledContent {
                    if has {
                        Button("更新") {}.buttonStyle(RowButtonStyle())
                    } else {
                        Button("更新") {}.buttonStyle(.bordered).controlSize(.small)
                    }
                } label: {
                    Text("列")
                }
                Text("列尾下面")
                comment
                Text("留言下面")
                Menu {} label: {
                    Text("加入").with(has) { $0.frame(maxHeight: .infinity).contentShape(.rect) }
                }
                .with(has) { $0.rowTouchTarget() }
                Text("選單下面")
            }
            .whole()
        }
    }

    /// The same comment, but with the menu as iOS makes it.
    @ViewBuilder private var comment: some View {
        let author = PersonItem(id: "he", name: "許家禾"), date = today.addingTimeInterval(-86400 * 40)
        if has {
            Comment("明天去拿", by: author, at: date) { Button("拷貝") {} }
        } else {
            AuthoredRow(
                picture: author.avatar, name: author.name,
                details: date.dayText(.numeric, withTime: true, today: today)
            ) {
                Menu {
                    Button("拷貝") {}
                } label: {
                    Text(Image(systemName: "ellipsis"))
                }
                .accessibilityLabel("許家禾的留言選項")
            } content: {
                Text("明天去拿")
            }
        }
    }

    @ViewBuilder private func textButton(_ title: String) -> some View {
        if has { Button(title) {}.touchTarget() } else { Button(title) {}.buttonStyle(.borderless) }
    }

    @ViewBuilder private var round: some View {
        let plus = Image(systemName: "plus")
        if has {
            Button {} label: { plus }.buttonStyle(RoundGlass(diameter: 40))
        } else {
            Button {} label: {
                plus.font(.system(size: 19))
                    .frame(width: 40, height: 40)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain)
        }
    }
}
