@testable import AppDesignSystem
import SwiftUI
import XCTest

/// What a list does on its page while the text grows, and below a title that is large or small.
@MainActor
final class PageTests: XCTestCase {
    /// Our parts ask iOS where they are and change something, which can change the answer. The app would lay out its
    /// page until iOS ends it, so `SystemReader` ends a debug build with "Feedback loop detected", and this test too.
    /// Something stands beside the list, because only then `columnMargins` has something to add.
    func testListSettlesAtEverySizeOfText() throws {
        let places = Places()
        let list = List {
            ItemHeader("三腳架", subtitle: "一次最多借7天").told("header", to: places)
            Section { LabeledContent("取件地點", value: "東館櫃台").told("place", to: places) }
            Section { ItemRow("露營燈", subtitle: "還沒處理 · 明天", isUnread: true).told("row", to: places) }
        }
        let desks = Picker("地點", selection: .constant(1)) { Text("東館").tag(1) }
        let pages: [(String, AnyView)] = [
            ("columnMargins", AnyView(list.columnMargins())),
            ("filterBar", AnyView(list.filterBar { Toggle("可借用", isOn: .constant(true)) })),
            ("segmentedBar", AnyView(list.segmentedBar { desks })),
        ]
        for (name, page) in pages {
            places.frames = [:]
            let shown = try Shown(NavigationStack { HStack(spacing: 0) { Color.teal.frame(width: 90); page } })
            let settled = { (size: UIContentSizeCategory) -> [String: CGRect] in
                shown.window.traitOverrides.preferredContentSizeCategory = size
                // `SystemReader` counts the answers until there was half a second without one.
                Shown.wait(0.7)
                return places.frames.mapValues(\.integral)
            }
            let before = settled(.large)
            XCTAssertEqual(before.count, 3, "\(name): \(before)")
            for size in Self.sizes {
                let frames = settled(size)
                XCTAssertTrue(frames.values.allSatisfy { $0.minX > 90 }, "\(name), \(size.rawValue): \(frames)")
            }
            XCTAssertEqual(settled(.large), before, "\(name): not where it was before the text grew")
            shown.close()
        }
    }

    private static let sizes: [UIContentSizeCategory] = [
        .extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
        .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge, .accessibilityExtraExtraLarge,
        .accessibilityExtraExtraExtraLarge,
    ]

    /// A page that says nothing has the title of the page before it: "Inherit the display mode from the previous
    /// navigation item." So after a small one a third page has a small one too. A list there gets no room below its last
    /// row: it only needs that while iOS can bring a large title back.
    func testThirdPageHasTheTitleOfTheSecond() throws {
        let large = try insets(second: .large, third: .large), small = try insets(second: .inline, third: .inline)
        XCTAssertGreaterThan(large.top, small.top + 20, "iOS has two titles of one height, so this proves nothing")
        XCTAssertGreaterThan(large.bottom, small.bottom + 5, "We leave the same below both, so this proves nothing")
        for (second, expected) in [(NavigationBarItem.TitleDisplayMode.large, large), (.inline, small)] {
            let found = try insets(second: second, third: .automatic)
            XCTAssertEqual(found.top, expected.top, accuracy: 1, "The title of iOS after \(second)")
            XCTAssertEqual(found.bottom, expected.bottom, accuracy: 1, "What we leave below it after \(second)")
        }
    }

    /// On an iPhone held sideways iOS writes a large title small, and nothing comes back with it. So a list gets no
    /// more room below its last row than below a small one.
    func testLargeTitleIsSmallOnAPhoneHeldSideways() throws {
        try Shown.turn(sideways: true)
        defer { XCTAssertNoThrow(try Shown.turn(sideways: false)) }
        let large = try insets(second: .large, third: .large), small = try insets(second: .inline, third: .inline)
        XCTAssertEqual(large.top, small.top, accuracy: 1, "iOS has a large title here, so the list needs its room")
        XCTAssertEqual(large.bottom, small.bottom, accuracy: 1, "What we leave below a large title that is small")
    }

    /// What is free above and below a list that is 30 too long for the third page.
    private func insets(
        second: NavigationBarItem.TitleDisplayMode, third: NavigationBarItem.TitleDisplayMode
    ) throws -> UIEdgeInsets {
        let state = ThirdPage()
        let shown = try Shown(ThreePages(state: state, second: second, third: third))
        for page in [2, 3] {
            state.path.append(page)
            Shown.wait(1)
        }
        let list = try XCTUnwrap(shown.all(UICollectionView.self).first { $0.visibleCells.count > 1 })
        let insets = list.adjustedContentInset
        state.middle += 30 - (list.contentSize.height + insets.top + insets.bottom - list.bounds.height)
        Shown.wait(0.7)
        defer { shown.close() }
        return list.adjustedContentInset
    }

    @Observable
    final class ThirdPage {
        var path: [Int] = []
        /// The height of the row in the middle.
        var middle: CGFloat = 60
    }

    private struct ThreePages: View {
        @Bindable var state: ThirdPage
        let second: NavigationBarItem.TitleDisplayMode
        let third: NavigationBarItem.TitleDisplayMode

        var body: some View {
            NavigationStack(path: $state.path) {
                Text("器材").navigationTitle("器材")
                    .navigationDestination(for: Int.self) { page in
                        if page == 2 {
                            Text("東館").navigationTitle("東館").navigationBarTitleDisplayMode(second)
                        } else {
                            list.navigationTitle("三腳架").navigationBarTitleDisplayMode(third)
                        }
                    }
            }
        }

        private var list: some View {
            List {
                Text("投影機")
                Color.clear.frame(height: state.middle)
                Text("最後一列")
            }
            .filterBar { Toggle("可借用", isOn: .constant(false)) }
        }
    }

    /// Who may only read sees words, and a tap on them opens no keyboard.
    func testWordsToReadTakeNoKeyboard() throws {
        let words = AttributedString("週六下午還回來，少一條電源線")
        let author = PersonItem(id: "he", name: "許家禾")
        let shown = try Shown(List {
            RichText(words)
            LabeledContent("備註", value: "少一條電源線")
            Comment("明天去拿", by: author, at: .now) { Button("拷貝") {} }
        })
        XCTAssertTrue(Shown.waits { shown.all(UICollectionViewCell.self).count >= 3 })
        XCTAssertEqual(shown.all(UITextField.self), [])
        XCTAssertEqual(shown.all(UITextView.self).filter { $0.isEditable }, [])
        shown.close()
    }
}
