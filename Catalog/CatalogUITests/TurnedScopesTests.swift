import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch: the scopes of a search beside a page on a large iPhone on its side and on an open
/// iPhone Duo, those of iOS and ours. Writes down where they stand, and judges nothing.
@MainActor
final class TurnedScopesTests: XCTestCase {
    func testScopesBesideAPage() throws {
        try skipUnlessWanted("iosfaults-search-scopes", in: "IOSFaults", devices: ["duo"])
        continueAfterFailure = true
        let isPhone = (ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone") == "iphone"
        for (name, scene) in [("ios", "IOSFaults/search-scopes"), ("ours", "Search/scopes-beside")] {
            let recorder = try ScreenRecorder("trial-scopes-\(name)", scene: scene), app = recorder.app
            if isPhone { layOnItsSide(app) }
            pause(3)
            let page = app.windows.firstMatch
            let (width, height) = (page.horizontalSizeClass.rawValue, page.verticalSizeClass.rawValue)
            print("SCOPES \(name): width \(width), height \(height) (1 is compact, 2 is regular), \(page.frame)")
            for list in app.collectionViews.allElementsBoundByIndex { print("SCOPES \(name): list \(list.frame)") }
            for one in app.segmentedControls.allElementsBoundByIndex { print("SCOPES \(name): segments \(one.frame)") }
            try recorder.shoot("beside")
            if isPhone { XCUIDevice.shared.orientation = .portrait }
        }
    }
}
