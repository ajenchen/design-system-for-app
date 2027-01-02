@testable import AppDesignSystem
import SwiftUI
import XCTest

/// A section that says why it is empty.
@MainActor
final class ContentStateTests: XCTestCase {
    /// Nothing can be done yet, and for a search the next step is another text.
    func testNoNextStepWhileLoadingOrSearching() throws {
        for (state, isShown) in [
            (ContentState.loading("正在載入工作坊"), false), (.noSearchResults("手鋸"), false), (.empty("沒有借用紀錄"), true),
            (.notFound("找不到這件器材"), true), (.noPermission("只有櫃台人員看得到"), true),
        ] {
            let places = Places()
            let page = try Shown(List {
                Section { ContentStateRow(state) { Button("去借器材") {}.told("next", to: places) } }
            })
            XCTAssertEqual(places.frames["next"] != nil, isShown, "\(state)")
            page.close()
        }
    }

    /// The words say it, and only a lock stands before them: ContentState.spec.md.
    func testOnlyALockStandsBeforeTheWords() {
        XCTAssertEqual(ContentStateRow(.noPermission("只有櫃台人員看得到")).systemImage, "lock")
        for state in [
            ContentState.offline, .empty("沒有借用紀錄", systemImage: "tray"), .failed("無法載入借用紀錄"),
            .noSearchResults("手鋸"), .notFound("找不到這件器材"),
        ] {
            XCTAssertNil(ContentStateRow(state).systemImage, "\(state)")
        }
    }
}
