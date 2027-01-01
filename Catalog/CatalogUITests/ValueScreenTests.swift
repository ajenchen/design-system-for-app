import XCTest

/// How Apple's apps write values, on pages with details and on forms: words, symbols, people and colours, what stands
/// where nothing is chosen, and what follows behind the value. The rule for `LabeledContent` follows them.
///
///     Record now: system-screens-values-calendar,system-screens-values-settings
///     Record now: system-screens-values-files
///     Record now: system-screens-text-settings
///     Record now: system-screens-loading-maps,system-screens-loading-news
@MainActor
final class ValueScreenTests: XCTestCase {
    func testCalendar() throws {
        let calendar = try SystemApp.start("values-calendar", "mobilecal", self)
        calendar.tap("add-plus-button", "加入")
        calendar.shootDown("empty")
        calendar.write("木工入門", in: "標題")
        for (field, value) in [
            ("repeat-cell", "每週"), ("calendar-selection-cell", ""), ("alert-cell", "10分鐘前"),
            ("second-alert-cell", "1小時前"), ("travel-time-cell", "30分鐘"),
        ] {
            guard calendar.tapBelow(field) else { continue }
            calendar.shoot("choose-\(field)")
            if value.isEmpty || !calendar.tap(value, isNeeded: false) { calendar.leavePage() }
        }
        calendar.shoot("chosen")
        calendar.tap("add-button", "完成", "加入")
        calendar.row("木工入門")?.tap()
        calendar.pause(2)
        calendar.shootDown("event")
        calendar.tap("編輯", "edit-button")
        calendar.shootDown("details")
        calendar.open()
        calendar.tap("add-plus-button", "加入")
        calendar.tap("提醒事項")
        calendar.shootDown("reminder")
        print("recorded system-screens-values-calendar")
    }

    func testSettings() throws {
        let pages = [
            ("language", ["一般", "語言與地區"]), ("keyboard", ["一般", "鍵盤"]), ("camera", ["相機"]),
            ("appearance", ["外觀"]),
            ("text", ["輔助使用", "顯示與文字大小", "放大文字"]), ("app", ["App", "行事曆"]),
        ]
        let settings = try SystemApp.start("values-settings", "Preferences", self, parts: pages.map(\.0))
        for (page, way) in pages where settings.parts.contains(page) {
            settings.open()
            settings.toFirstPage()
            guard way.allSatisfy({ settings.tapBelow($0) }) else { continue }
            settings.shootDown(page)
        }
        print("recorded system-screens-values-settings")
    }

    func testFiles() throws {
        let files = try SystemApp.start("values-files", "DocumentsApp", self)
        files.tap("瀏覽", isNeeded: false)
        files.tap("我的iPhone", "我的iPad", "DOC.sidebar.item.我的iPhone", isNeeded: false)
        files.tap("更多", "more")
        files.tap("新增檔案夾")
        files.type("表格\n")
        files.pause(2)
        files.row("表格")?.press(forDuration: 1.5)
        files.pause(1)
        files.shoot("menu")
        files.tap("取得資訊", "Get Info")
        files.shootDown("info")
        print("recorded system-screens-values-files")
    }

    /// Pages with nothing but a text or two, which open from a row: does the text count when one goes back, or only
    /// with a button?
    func testTextPagesOfSettings() throws {
        let settings = try SystemApp.start("text-settings", "Preferences", self)
        for (page, way) in [
            ("replacement", ["一般", "鍵盤", "替代文字"]), ("pronunciation", ["輔助使用", "語音內容", "發音"]),
        ] {
            settings.open()
            settings.toFirstPage()
            guard way.allSatisfy({ settings.tapBelow($0) }) else { continue }
            settings.shoot("\(page)-list")
            settings.tap("加入", "add", "新增")
            settings.shoot("\(page)-new")
            goBack(from: page, in: settings)
        }
        print("recorded system-screens-text-settings")
    }

    /// Writes into the first text that is there, leaves the way one came, and shows what is left of it.
    private func goBack(from page: String, in system: SystemApp) {
        let field = system.app.textFields.firstMatch
        if field.exists, field.isHittable { field.tap() }
        system.type("木工坊")
        system.shoot("\(page)-written")
        system.back()
        system.shoot("\(page)-left", isQuestion: true)
    }

    /// What Maps and News show while they fetch something: grey blocks, a spinner or nothing.
    func testLoadingOfMaps() throws {
        let maps = try SystemApp.start("loading-maps", "Maps", self)
        maps.write("Apple Park\n", in: "搜尋地圖", "搜尋", "Search Maps", "MapsSearchTextField")
        maps.shootAtOnce("place")
        print("recorded system-screens-loading-maps")
    }

    func testLoadingOfNews() throws {
        let news = try SystemApp.start("loading-news", "news", self)
        news.app.terminate()
        news.app.launch()
        news.shootAtOnce("start", count: 10)
        print("recorded system-screens-loading-news")
    }
}
