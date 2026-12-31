import AppDesignSystem
import SpecRecorder
import SwiftUI

enum TypographyExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "styles": TextStyles()
        case "screen": TextOnAScreen()
        case "growing": GrowingText()
        default: MissingExample(id: id)
        }
    }
}

/// Text that tells Dev Mode which style it has.
private struct StyledText: View {
    private let text: String
    private let style: Font.TextStyle
    private let weight: Font.Weight?

    init(_ text: String, _ style: Font.TextStyle, weight: Font.Weight? = nil) {
        self.text = text
        self.style = style
        self.weight = weight
    }

    var body: some View {
        Text(text)
            .font(.system(style, weight: weight))
            .foregroundStyle(Color(.label))
            .spec("Text", label: text, tokens: [
                .font(style, weight: weight), .foreground("Color(.label)", Color(.label)),
            ])
    }
}

private struct TextStyles: View {
    var body: some View {
        List {
            Section("自己排的內容") {
                line("請在櫃台出示借用證。", .body, nil, "段落")
                line("第三週：認識星座", .headline, nil, "內容裡的小標題")
                line("128", .title2, .bold, "單獨一個大數字")
                line("本月借出", .callout, nil, "大數字的名稱")
            }
            Section("iOS和元件給的") {
                line("器材借用", .largeTitle, .bold, "第一層畫面的標題")
                line("圖書室 · 一樓", .subheadline, nil, "列的說明、標籤")
                line("最多可以借5天。", .footnote, nil, "分組下方的說明")
            }
        }
    }

    private func line(_ sample: String, _ style: Font.TextStyle, _ weight: Font.Weight?, _ use: String) -> some View {
        LabeledContent(use) { StyledText(sample, style, weight: weight) }
    }
}

private struct TextOnAScreen: View {
    var body: some View {
        List {
            ItemHeader("認識春天的星座", subtitle: "圖書室 · 每週五\(SampleData.time(19))") {
                Avatar(.symbol("moon.stars", hue: .indigo), shape: .thing, size: .header)
            }
            Section("課程") {
                LabeledContent("名額", value: "16人")
                LabeledContent("費用", value: "免費")
                ItemRow("天文望遠鏡", subtitle: "現場提供，不用自己帶") {
                    Avatar(.symbol("binoculars", hue: .blue), shape: .thing)
                }
            }
            Section {
                StyledText("從獅子座開始，學會用三顆亮星找到春季大三角，再輪流用望遠鏡看月球的坑洞。", .body)
            } header: {
                Text("內容")
            } footer: {
                Text("下雨改在室內進行，前一天會通知。")
            }
        }
    }
}

private struct GrowingText: View {
    var body: some View {
        List {
            Section("三月") {
                LabeledContent("本月借出", value: "128件")
                LabeledContent("預約中", value: "36件")
                LabeledContent("逾期", value: "2件")
            }
            Section("快到期") {
                ItemRow("附收納袋的輕量碳纖維三腳架", subtitle: "攝影棚櫃台，\(SampleData.day(4))歸還") {
                    Avatar(.symbol("camera.aperture", hue: .indigo), shape: .thing)
                }
                ItemRow("投影機", tag: Tag("逾期", hue: .orange)) {
                    Avatar(.symbol("videoprojector", hue: .purple), shape: .thing)
                }
            }
        }
        // The names are nowhere else, so none of them may be cut.
        .rows(.fromTop)
    }
}
