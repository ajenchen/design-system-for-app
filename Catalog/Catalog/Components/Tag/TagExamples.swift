import AppDesignSystem
import SwiftUI

enum TagExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "status": StatusTags()
        case "hues": HueTags()
        case "neutral": NeutralTags()
        case "longest": LongestTag()
        case "token": TokenOfSystem()
        case "token-symbol": TokenOfSystem(symbol: "pencil")
        default: MissingExample(id: id)
        }
    }
}

private struct StatusTags: View {
    var body: some View {
        List(LoanStatus.allCases) { status in
            ItemRow(status.example, tag: status.tag)
        }
    }
}

private struct HueTags: View {
    private let workshops = [
        "認識春天的星座", "在陽台種菜", "做一個書架", "替舞台打光", "學會心肺復甦術", "第一次搭帳篷", "第一次做酸種麵包", "讀懂等高線地圖",
        "浮潛入門", "拍好一張人像", "烏克麗麗入門", "縫一個帆布袋",
    ]

    var body: some View {
        List(Array(Hue.allCases.enumerated()), id: \.element) { index, hue in
            ItemRow(workshops[index], tag: Tag(SampleData.topics[index], hue: hue))
        }
    }
}

private struct NeutralTags: View {
    var body: some View {
        List {
            ItemRow("夏天的觀星營", tag: Tag("草稿"))
            ItemRow("二手書交換日", tag: Tag("草稿", systemImage: "pencil"))
        }
    }
}

private struct LongestTag: View {
    var body: some View {
        List {
            ItemRow("集塵機", tag: Tag("東館二樓木工教室和陶藝教室一起用的大型器材", hue: .turquoise))
        }
        .rows(.fromTop)
    }
}

/// The proof of the measures: the words that iOS puts in a search field, and our tag below.
private struct TokenOfSystem: View {
    var symbol: String?

    /// The word grows, but the field stays as high as it is and would cut it off. In a field that is only a little higher
    /// than the word, iOS draws the largest word below the middle and past the end of the row.
    @ScaledMetric private var height = 44

    var body: some View {
        List {
            SearchWords(symbol: symbol).frame(height: height)
            Tag("草稿", systemImage: symbol)
        }
    }
}

private struct SearchWords: UIViewRepresentable {
    let symbol: String?

    func makeUIView(context: Context) -> UISearchTextField {
        let field = UISearchTextField()
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.accessibilityLabel = "iOS的搜尋欄"
        // Only the token: at the largest text it would lie on the magnifier and on the rim of the field.
        field.borderStyle = .none
        field.leftView = nil
        field.insertToken(UISearchToken(icon: symbol.flatMap { UIImage(systemName: $0) }, text: "草稿"), at: 0)
        return field
    }

    func updateUIView(_ field: UISearchTextField, context: Context) {}
}
