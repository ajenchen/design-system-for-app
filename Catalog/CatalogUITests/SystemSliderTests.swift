import XCTest

/// Where Settings puts the name, the ends and the value of a slider. `Slider` follows it.
///
///     Record now: system-screens-sliders on iphone
@MainActor
final class SystemSliderTests: XCTestCase {
    func testSlidersOfSettings() throws {
        let settings = try SystemApp.start("sliders", "Preferences", self)
        settings.tapBelow("外觀", "顯示與亮度", "螢幕顯示與亮度")
        settings.shootDown("brightness")
        for (page, names) in [
            ("larger-text", ["顯示與文字大小", "放大文字"]), ("speech", ["語音內容"]), ("hearing", ["音訊與視覺"]),
            ("hover-text", ["懸浮文字", "顯示大小"]),
        ] {
            settings.open()
            settings.tapBelow("輔助使用", "com.apple.settings.accessibility")
            guard names.allSatisfy({ settings.tapBelow($0) }) else { continue }
            settings.shootDown(page)
        }
        settings.open()
        settings.tapBelow("輔助使用", "com.apple.settings.accessibility")
        settings.tapBelow("顯示與文字大小")
        settings.switchOn("降低白點值")
        settings.shoot("white-point")
        print("recorded system-screens-sliders")
    }
}
