@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Pulling a sheet with changes down.
@MainActor
final class SheetTests: XCTestCase {
    @MainActor @Observable
    final class Model { var page = 0 }

    private struct Page: View {
        let model: Model

        var body: some View {
            Color.clear.sheet(isPresented: .constant(true)) {
                NavigationStack {
                    Text("器材").sheetCancelButton(hasChanges: true).id(model.page)
                }
            }
        }
    }

    /// The page of a sheet is made again when its identity changes, such as after loading.
    func testAsksAfterItsPageIsMadeAgain() throws {
        let model = Model(), shown = try Shown(Page(model: model))
        defer { shown.close() }
        var sheet: UIPresentationController? {
            shown.window.rootViewController?.presentedViewController?.presentationController
        }
        XCTAssertTrue(Shown.waits { sheet?.delegate is SheetPull.Listener }, "It does not listen")
        for page in 1...3 {
            model.page = page
            Shown.wait(1)
            let delegate = sheet?.delegate
            print("WAYS sheet, made again \(page): \(delegate.map { "\(type(of: $0))" } ?? "nobody")")
            XCTAssertTrue(delegate is SheetPull.Listener, "Made again \(page): nobody asks")
        }
    }
}
