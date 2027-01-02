import SpecRecorderTesting
import XCTest

/// How high the chart of a page in Health is, how it shows the bar that somebody touches, and where the
/// number stands beside a small chart. `Chart` takes all three from there.
@MainActor
final class HealthChartTests: XCTestCase {
    func testStepsInHealth() throws {
        let health = try SystemApp.start("health-steps", "Health", self)
        health.leaveWelcome()
        try openSteps(in: health)
        health.shoot("empty")
        health.tap("加入資料", "加入", "新增資料", "Add Data", "Add")
        health.shoot("form")
        health.write("5200", in: "步數", "Steps", "步")
        health.tap("加入", "完成", "Add", "Done")
        health.pause(3)
        health.shoot("chart")
        // In the middle of what is above the first words below the chart.
        health.app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(forDuration: 1.5)
        health.shoot("touched")
        // The steps are pinned from the start, and get their card on the first page as soon as there are some.
        health.open()
        health.pause(3)
        health.shoot("card")
        // Whether the chart grows with the text.
        health.open(largest: true)
        try openSteps(in: health)
        health.shoot("chart-largest")
        print("recorded system-screens-health-steps")
    }

    /// In the simulator Health lists nothing by itself, but its page has an address.
    private func openSteps(in health: SystemApp) throws {
        let page = "x-apple-health://SampleType/HKQuantityTypeIdentifierStepCount"
        health.app.open(try XCTUnwrap(URL(string: page)))
        health.pause(3)
    }
}
