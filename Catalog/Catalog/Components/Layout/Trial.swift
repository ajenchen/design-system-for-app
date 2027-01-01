@testable import AppDesignSystem
import SwiftUI
import UIKit

/// Temporary: where iOS opens a menu that is a row by itself, how high a field is in a scroll view, and what iOS takes back
/// in a list. Nothing here is ours but what is around the field 「c」.
struct Trial: View {
    enum Kind { case menus, fields(DynamicTypeSize), list }

    let kind: Kind

    var body: some View {
        switch kind {
        case .menus: TrialMenus()
        case .fields(let size): TrialFields().environment(\.dynamicTypeSize, size)
        case .list: List { TrialText() }
        }
    }
}

private struct TrialMenus: View {
    var body: some View {
        List {
            Section("iOS") {
                Menu("加入照片") { Button("選擇照片") {} }
                Button("下一列") {}
            }
            Section("shape around the menu") {
                Menu("加入影片") { Button("選擇照片") {} }.contentShape(.rect)
                Button("下一列") {}
            }
            Section("shape around the label") {
                Menu { Button("選擇照片") {} } label: { Text("加入檔案").contentShape(.rect) }
                Button("下一列") {}
            }
            Section("label as wide as the row") {
                Menu { Button("選擇照片") {} } label: {
                    Text("加入錄音").frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                Button("下一列") {}
            }
        }
    }
}

private struct TrialFields: View {
    @State private var heights: [String: CGFloat] = [:]

    var body: some View {
        List {
            field("a")
            ScrollView { field("b") }.fixedSize(horizontal: false, vertical: true).modifier(measured("b around"))
            AsHighAsItsContent { ScrollView { field("c") } }.modifier(measured("c around"))
            Text(heights.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
                .dynamicTypeSize(.large)
                .accessibilityIdentifier("heights")
        }
    }

    private func field(_ name: String) -> some View {
        TextField("留言", text: .constant("少一條\n電源線"), axis: .vertical)
            .accessibilityIdentifier("field-" + name)
            .modifier(measured(name))
    }

    private func measured(_ name: String) -> Height { Height { heights[name] = $0 } }

    /// What SwiftUI says, beside what the test sees.
    struct Height: ViewModifier {
        let write: (CGFloat) -> Void

        func body(content: Content) -> some View {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { write($0) }
        }
    }
}

/// `UITextView` with two items of a list, as the panel of iOS makes them.
private struct TrialText: UIViewRepresentable {
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(), style = NSMutableParagraphStyle()
        style.textLists = [NSTextList(markerFormat: .hyphen, options: 0)]
        view.isScrollEnabled = false
        view.accessibilityIdentifier = "text"
        view.attributedText = NSAttributedString(
            string: "手套\n鞋子", attributes: [.font: UIFont.preferredFont(forTextStyle: .body), .paragraphStyle: style]
        )
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        proposal.width.map { width in
            let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            return CGSize(width: width, height: size.height)
        }
    }
}
