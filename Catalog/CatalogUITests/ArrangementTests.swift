import SpecRecorderTesting
import XCTest

/// A picture and the steps that go with it. iOS shows only one of two parts on a phone that is held sideways, and
/// Apple asks for the other one as well: "Provide access to the same controls and content regardless of how someone
/// holds or views the device" (Designing for iPhone Duo).
@MainActor
final class ArrangementTests: XCTestCase {
    func testBothPartsStayWhenThePhoneTurns() throws {
        try skipUnlessWanted("layout-arrangement", in: "Layout", devices: ["ipad", "duo", "duo-folded"])
        continueAfterFailure = true
        let ios = try ScreenRecorder("layout-arrangement-ios-turned", scene: "Layout/arrangement-ios")
        try look(at: ios)
        try ios.finish()
        let recorder = try ScreenRecorder("layout-arrangement-turned", scene: "Layout/arrangement"), app = recorder.app
        try look(at: recorder) { name in
            XCTAssertTrue(app.images["架好的望遠鏡"].firstMatch.isHittable, "\(name): no picture")
            XCTAssertTrue(app.cells.firstMatch.isHittable, "\(name): no steps")
        }
        for _ in 1...8 {
            try recorder.turn(isWide: true)
            try recorder.turn(isWide: false)
        }
        print("TURNED 16 times")
        try recorder.finish()
    }

    private func look(at recorder: ScreenRecorder, _ check: (String) -> Void = { _ in }) throws {
        let isWide = recorder.screen.width > recorder.screen.height
        for (name, isWide) in [("before", isWide), ("turned", !isWide), ("back", isWide)] {
            try recorder.turn(isWide: isWide)
            try recorder.shoot(name)
            check(name)
        }
    }
}
