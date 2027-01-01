import SpecRecorderTesting
import XCTest

/// A picture and the steps that go with it. iOS shows only one of two parts on a phone that somebody holds sideways, and
/// Apple asks for the other one as well: "Provide access to the same controls and content regardless of how someone holds
/// or views the device" (Designing for iPhone Duo).
@MainActor
final class ArrangementTests: XCTestCase {
    func testBothPartsStayWhenThePhoneTurns() throws {
        let isWanted = try ScreenRecorder.isWanted(
            "layout-arrangement", in: "Layout", devices: ["ipad", "duo", "duo-folded"]
        )
        try XCTSkipUnless(isWanted, "This run does not record it")
        continueAfterFailure = true
        let ios = try ScreenRecorder("layout-arrangement-ios-turned", scene: "Layout/arrangement-ios")
        try look(at: ios)
        try ios.finish()
        let recorder = try ScreenRecorder("layout-arrangement-turned", scene: "Layout/arrangement"), app = recorder.app
        try recorder.restart(.largest)
        // Somebody is at the third step. It is still there when the phone is turned, and turned back.
        let step = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '先用低倍'")).firstMatch
        for _ in 0..<6 where !(step.exists && recorder.screen.contains(step.frame)) { app.swipeUp(velocity: .slow) }
        try look(at: recorder) { name in
            let picture = app.images["架好的望遠鏡"].firstMatch
            XCTAssertTrue(picture.exists && picture.isHittable, "\(name): no picture")
            XCTAssertTrue(step.exists && recorder.screen.intersects(step.frame), "\(name): the step is gone")
        }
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
