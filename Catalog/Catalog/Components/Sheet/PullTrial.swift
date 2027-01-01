import AppDesignSystem
import SwiftUI

/// Temporary: what moves when somebody pulls at the second page of a sheet, and whom iOS asks. `PullTrialTests` prints it.
struct PullTrial: View {
    /// `first` stays on the first page. `rising` goes to the second one while the sheet still comes up, the others wait
    /// for a tap: `plain` to a list without search, `people` to our list of people, `changed` with somebody chosen.
    let way: String

    @State private var isShown = true
    @State private var path: [Int] = []
    @State private var people: [PersonItem]
    @State private var watch = PullWatch()

    init(way: String) {
        self.way = way
        _people = State(initialValue: way == "changed" ? [Volunteers.all[1]] : [])
    }

    var body: some View {
        PullReport(watch: watch)
            .sheet(isPresented: $isShown) {
                NavigationStack(path: $path) {
                    Form {
                        NavigationLink("打開", value: 2)
                        PullReport(watch: watch)
                    }
                    .navigationTitle("第一頁")
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationDestination(for: Int.self) { _ in
                        second
                            .overlay(alignment: .bottom) { PullReport(watch: watch).allowsHitTesting(false) }
                            .navigationTitle("第二頁")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                    .sheetCancelButton(hasChanges: !people.isEmpty)
                }
                .task { if way == "rising" { path = [2] } }
            }
            .task { await watch.run() }
    }

    @ViewBuilder private var second: some View {
        if way == "plain" {
            List(0..<30, id: \.self) { Text("第\($0)列") }
        } else {
            PeoplePicker(Volunteers.all, selection: $people)
        }
    }
}

private struct PullReport: View {
    let watch: PullWatch

    var body: some View { Text(watch.text).font(.caption2).accessibilityIdentifier("pull-report") }
}

/// Looks thirty times a second, also while a finger is down.
@MainActor
@Observable
private final class PullWatch {
    private(set) var text = "…"
    @ObservationIgnored private var sheetTops: [Int] = []
    @ObservationIgnored private var listTops: [Int] = []
    @ObservationIgnored private var hands: [String] = []

    func run() async {
        while !Task.isCancelled {
            look()
            try? await Task.sleep(for: .milliseconds(33))
        }
    }

    private func look() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.first?.keyWindow,
              let sheet = window.rootViewController?.presentedViewController, let controller = sheet.presentationController
        else { return }
        var views: [UIView] = [window]
        var active: [String] = []
        var list: UIScrollView?
        while let view = views.popLast() {
            views += view.subviews
            if let one = view as? UICollectionView { list = one }
            for hand in view.gestureRecognizers ?? [] where hand.state == .began || hand.state == .changed {
                active.append("\(type(of: hand)) on \(type(of: view))")
            }
        }
        add(Int(sheet.view.convert(CGPoint.zero, to: nil).y), to: &sheetTops)
        if let list { add(Int(list.contentOffset.y + list.adjustedContentInset.top), to: &listTops) }
        for one in active where !hands.contains(one) { hands.append(one) }
        // Not while a finger is down: a new text could disturb what it does.
        guard active.isEmpty else { return }
        let pages = all(below: sheet)
        let first = pages.compactMap { $0 as? UINavigationController }.first?.viewControllers.first
        let asked = controller.delegate
        let mayClose: Bool = asked?.presentationControllerShouldDismiss?(controller) ?? true
        let modal: [String] = pages.filter { $0.isModalInPresentation }.map { String(name(of: $0).prefix(40)) }
        let isFirstThere: Bool = first?.viewIfLoaded?.window != nil
        var now = "sheet at \(sheetTops); list at \(listTops); hands \(hands)"
        now += "; asks \(name(of: asked)); may close \(mayClose); modal \(modal)"
        now += "; first page in window \(isFirstThere); over it \(name(of: sheet.presentedViewController))"
        if now != text { text = now }
    }

    private func name(of one: Any?) -> String { one.map { String(describing: type(of: $0)) } ?? "nobody" }

    /// Only the turns: a way down and up again is three numbers.
    private func add(_ value: Int, to values: inout [Int]) {
        guard let last = values.last else { return values.append(value) }
        guard value != last else { return }
        let goesOn = values.count > 1 && (values[values.count - 2] < last) == (last < value)
        if goesOn { values.removeLast() }
        values.append(value)
    }

    private func all(below page: UIViewController) -> [UIViewController] {
        [page] + page.children.flatMap { all(below: $0) }
    }
}
