import AppDesignSystem
import SwiftUI

extension View {
    /// Moves a list up by a fixed amount once its page stands still, as a finger would, so that pictures of several
    /// pages show the same place. The list is called `scrolled` from then on.
    func scrolled(by amount: CGFloat) -> some View { background(ListScroller(amount: amount)) }
}

private struct ListScroller: UIViewRepresentable {
    let amount: CGFloat

    func makeUIView(context: Context) -> ScrollingView { ScrollingView(amount: amount) }
    func updateUIView(_ view: ScrollingView, context: Context) {}
}

private final class ScrollingView: UIView {
    private let amount: CGFloat

    init(amount: CGFloat) {
        self.amount = amount
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        Task {
            while window != nil {
                try? await Task.sleep(for: .milliseconds(100))
                guard let list = nearestList else { continue }
                return await list.scrollOnceStill(by: amount)
            }
        }
    }
}

extension UIView {
    /// The list in front of this view, or beside it: the first one in the nearest view around this one that has a list.
    var nearestList: UICollectionView? {
        var parent = superview
        while let view = parent {
            if let list = view.firstList { return list }
            parent = view.superview
        }
        return nil
    }

    private var firstList: UICollectionView? {
        if let list = self as? UICollectionView { return list }
        for view in subviews {
            if let list = view.firstList { return list }
        }
        return nil
    }
}

extension UIScrollView {
    func scrollOnceStill(by amount: CGFloat) async {
        var covered = CGFloat.nan
        while covered != adjustedContentInset.top {
            covered = adjustedContentInset.top
            try? await Task.sleep(for: .milliseconds(500))
        }
        setContentOffset(CGPoint(x: contentOffset.x, y: contentOffset.y + amount), animated: false)
        accessibilityIdentifier = "scrolled"
    }
}

/// Who borrowed the tripod, week after week: the same long list on every page that is compared.
enum LoanHistory {
    struct Loan: Identifiable {
        let id: Int
        let day, person: String
    }

    static let loans = (1...30).map { week in
        Loan(id: week, day: SampleData.day(-7 * week), person: SampleData.people[week % SampleData.people.count].name)
    }

    static let pages = ["資料", "預約", "紀錄"]
    static let distance: CGFloat = 200
}

struct LoanRows: View {
    var count = LoanHistory.loans.count

    var body: some View {
        ForEach(LoanHistory.loans.prefix(count)) { LabeledContent($0.day, value: $0.person) }
    }
}

/// Our row below the title while the list is behind it.
struct ScrolledSegments: View {
    @State private var page = LoanHistory.pages[2]

    var body: some View {
        NavigationStack {
            List { LoanRows() }
                .scrolled(by: LoanHistory.distance)
                .segmentedBar {
                    Picker("內容", selection: $page) {
                        ForEach(LoanHistory.pages, id: \.self) { Text($0).tag($0) }
                    }
                }
                .navigationTitle("三腳架")
                // The page of one thing has a small title: `settings-general`.
                .navigationBarTitleDisplayMode(.inline)
                .sharesTheThing()
        }
    }
}

/// What iOS itself puts there: its search field.
struct ScrolledSearch: View {
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List { LoanRows() }
                .scrolled(by: LoanHistory.distance)
                .navigationTitle("三腳架")
                // The page of one thing has a small title: `settings-general`.
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜尋")
                .sharesTheThing()
        }
    }
}

extension View {
    /// On an iPhone Duo it stands beside the list, below the camera, and the picture shows how near to the edge of the bar.
    fileprivate func sharesTheThing() -> some View {
        toolbar { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: "三腳架") } }
    }
}
