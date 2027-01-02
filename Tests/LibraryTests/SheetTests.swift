@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// What asks before a sheet with changes goes.
@MainActor
final class SheetTests: XCTestCase {
    @MainActor @Observable
    final class Model {
        var path: [Int] = []
        /// The page that somebody searches on.
        var searched: Int?
        var words = ""
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            Color.clear.sheet(isPresented: .constant(true)) {
                NavigationStack(path: $model.path) {
                    page(1, "投影機")
                        .navigationDestination(for: Int.self) { page($0, "林以澄") }
                        .sheetCancelButton(hasChanges: true)
                }
            }
        }

        private func page(_ number: Int, _ words: String) -> some View {
            List { Text(words) }.searchable(text: $model.words, isPresented: isSearched(number))
        }

        private func isSearched(_ page: Int) -> Binding<Bool> {
            Binding { model.searched == page } set: { isSearched in
                if isSearched { model.searched = page } else if model.searched == page { model.searched = nil }
            }
        }
    }

    /// What iOS says when somebody pulls a sheet with changes down, on each of its pages, also while they search there.
    func testEveryPageAsksWhileSomebodySearches() throws {
        for (page, isSearching) in [(1, false), (1, true), (2, false), (2, true)] {
            let model = Model(), shown = try Shown(Page(model: model))
            defer { shown.close() }
            let when = "page \(page)\(isSearching ? ", searching" : "")"
            let root = try XCTUnwrap(shown.window.rootViewController)
            XCTAssertTrue(Shown.waits { root.presentedViewController != nil }, "\(when): there is no sheet")
            let sheet = try XCTUnwrap(root.presentedViewController?.presentationController)
            Shown.wait(1)
            if page > 1 { model.path = [page] }
            Shown.wait(1)
            if isSearching { model.searched = page }
            Shown.wait(1)
            let isWriting = shown.all(UISearchTextField.self).contains { $0.isFirstResponder }
            XCTAssertEqual(isWriting, isSearching, "\(when): this proves nothing")
            XCTAssertEqual(questions(in: root), [], "\(when): this proves nothing")
            for time in ["once", "twice"] {
                sheet.delegate?.presentationControllerDidAttemptToDismiss?(sheet)
                XCTAssertTrue(Shown.waits { !self.questions(in: root).isEmpty }, "\(when): nothing asks")
                Shown.wait(0.5)
                XCTAssertEqual(questions(in: root).count, 1, "\(when), pulled \(time)")
            }
        }
    }

    /// The questions in front of this and of every page in it. More than one page can name the same.
    private func questions(in page: UIViewController) -> Set<UIViewController> {
        let inside = (page.children + [page.presentedViewController].compactMap { $0 }).map { questions(in: $0) }
        return inside.reduce(page is UIAlertController ? [page] : []) { $0.union($1) }
    }
}
