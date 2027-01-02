import AppDesignSystem
import SpecRecorder
import SwiftUI

enum ColorExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "text": TextColors()
        case "backgrounds": BackgroundColors()
        case "accent": AccentInUse()
        case "status": StatusColors()
        case "hues": HuesAndContrast()
        case "contrast":
            IncreasedContrast { StatusColors() }
                // As far down as every other list, below the line of the Home indicator.
                .ignoresSafeArea(edges: .bottom)
                // iOS makes this ground darker as well. Without it the bars would keep the usual one.
                .background { IncreasedContrast { Color(.systemGroupedBackground) }.ignoresSafeArea() }
        default: MissingExample(id: id)
        }
    }
}

private struct TextColors: View {
    var body: some View {
        List {
            Section {
                line("三腳架", "名稱、內文、標題", "label", Color(.label))
                line("\(SampleData.time(13))起可以取件", "說明、欄位的值", "secondaryLabel", Color(.secondaryLabel))
                line("未設定", "沒有值，跟有值時同一個顏色", "secondaryLabel", Color(.secondaryLabel))
                line("搜尋器材", "輸入框裡的提示", "placeholderText", Color(.placeholderText))
            }
            Section {
                Button("查看借用規則") {}
                    .spec(
                        "Button", label: "查看借用規則",
                        tokens: [.foreground("Color.accentColor", .accentColor), .font(.body)],
                        usage: "Button(\"查看借用規則\") { … }"
                    )
            } footer: {
                Text("可以按的字，系統會自己畫成主色。")
            }
        }
    }

    private func line(_ sample: String, _ use: String, _ name: String, _ color: Color) -> some View {
        LabeledContent {
            Text(name)
        } label: {
            Text(sample)
                .foregroundStyle(color)
                .spec("Text", label: sample, tokens: [.font(.body), .foreground("Color(.\(name))", color)])
            Text(use)
        }
    }
}

private struct BackgroundColors: View {
    private struct Layer {
        let use: String
        let name: String
        let color: Color
    }

    private let grouped = [
        Layer(use: "整頁", name: "systemGroupedBackground", color: Color(.systemGroupedBackground)),
        Layer(use: "一組列", name: "secondarySystemGroupedBackground", color: Color(.secondarySystemGroupedBackground)),
        Layer(use: "列裡的區塊", name: "tertiarySystemGroupedBackground", color: Color(.tertiarySystemGroupedBackground)),
    ]
    private let plain = [
        Layer(use: "整頁", name: "systemBackground", color: Color(.systemBackground)),
        Layer(use: "頁面裡的區塊", name: "secondarySystemBackground", color: Color(.secondarySystemBackground)),
        Layer(use: "區塊裡的區塊", name: "tertiarySystemBackground", color: Color(.tertiarySystemBackground)),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                Text("清單和表單").font(.headline)
                stack(grouped[...])
                Text("其他畫面").font(.headline)
                stack(plain[...])
            }
            .scenePadding(.vertical)
            .pageMargins()
        }
    }

    private func stack(_ layers: ArraySlice<Layer>) -> AnyView {
        guard let layer = layers.first else { return AnyView(EmptyView()) }
        let isPage = layers.count == grouped.count
        let content = VStack(alignment: .leading) {
            Text(layer.use)
            Text(layer.name)
            stack(layers.dropFirst())
        }
        .specContent()
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(layer.color)
        // The page itself has the colour of the screen here, so a line shows where it ends.
        .border(isPage ? Color(.separator) : .clear)
        .spec("Background", label: layer.use, tokens: [.background("Color(.\(layer.name))", layer.color)])
        return AnyView(content)
    }
}

private struct AccentInUse: View {
    @State private var place = SampleData.places[2]

    var body: some View {
        List {
            Section("取件地點") {
                Picker("取件地點", selection: $place) {
                    ForEach(SampleData.places.prefix(4)) { place in
                        Text(place.name).tag(place)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section {
                Button("查看各館開放時間") {}
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("確認借用", systemImage: "checkmark", role: .confirm) {}
            }
        }
    }
}

private struct StatusColors: View {
    private struct Status: Identifiable {
        let id: String
        let symbol: String
        let event: String
        let message: String
        let icon, text: ColorToken
    }

    private let all = [
        Status(
            id: "success", symbol: "checkmark.circle", event: "三腳架已歸還", message: "押金已退回",
            icon: .success, text: .successText
        ),
        Status(
            id: "warning", symbol: "exclamationmark.triangle", event: "投影機明天到期", message: "只剩最後一天",
            icon: .warning, text: .warningText
        ),
        Status(
            id: "error", symbol: "exclamationmark.circle", event: "補光燈逾期兩天", message: "請先歸還再借",
            icon: .error, text: .errorText
        ),
        Status(
            id: "info", symbol: "info.circle", event: "露營燈已預約", message: "週六開放取件",
            icon: .info, text: .infoText
        ),
    ]

    var body: some View {
        List {
            Section {
                ForEach(all) { status in
                    Label {
                        Text(status.event)
                        Text(status.message)
                            .foregroundStyle(status.text.color)
                            .spec(
                                "Text", label: status.message,
                                tokens: [
                                    .font(.subheadline),
                                    .foreground("ColorToken." + status.text.name, status.text.color),
                                ]
                            )
                    } icon: {
                        symbol(status)
                    }
                }
            } header: {
                Text("符號和有顏色的字")
            }
        }
    }

    private func symbol(_ status: Status) -> some View {
        Image(systemName: status.symbol)
            .foregroundStyle(status.icon.color)
            .accessibilityHidden(true)
            .spec(
                "Image", label: status.symbol,
                tokens: [.foreground("ColorToken." + status.icon.name, status.icon.color)]
            )
    }
}

private struct HuesAndContrast: View {
    var body: some View {
        List {
            Section("前面是平常，後面是增加對比") {
                ForEach(Array(zip(Hue.allCases, SampleData.topics)), id: \.0) { hue, topic in
                    LabeledContent(String(describing: hue)) {
                        ViewThatFits(in: .horizontal) {
                            HStack { samples(hue, topic) }
                            VStack(alignment: .leading) { samples(hue, topic) }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func samples(_ hue: Hue, _ topic: String) -> some View {
        Tag(topic, hue: hue)
        IncreasedContrast { Tag(topic, hue: hue) }
    }
}

/// Shows its content the way it looks while the person has Increase Contrast turned on.
private struct IncreasedContrast<Content: View>: UIViewControllerRepresentable {
    @ViewBuilder let content: Content

    func makeUIViewController(context: Context) -> UIHostingController<Content> {
        let controller = UIHostingController(rootView: content)
        controller.traitOverrides.accessibilityContrast = .high
        controller.view.backgroundColor = .clear
        controller.safeAreaRegions = []
        return controller
    }

    func updateUIViewController(_ controller: UIHostingController<Content>, context: Context) {
        controller.rootView = content
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize, uiViewController controller: UIHostingController<Content>, context: Context
    ) -> CGSize? {
        controller.sizeThatFits(in: proposal.replacingUnspecifiedDimensions(by: UIView.layoutFittingExpandedSize))
    }
}
