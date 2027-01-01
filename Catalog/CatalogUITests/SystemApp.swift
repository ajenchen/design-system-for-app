import UIKit
import XCTest

/// One of Apple's apps in the simulator: how to find something in it, and how to keep what is on the screen in the same
/// form as a recording of ours, so that the two can be compared.
@MainActor
struct SystemApp {
    let app: XCUIApplication
    private let bundle: String
    private let name: String
    private let folder: URL
    let device: String
    /// The parts of the walk that somebody asked for.
    let parts: [String]

    /// Skips the test when nobody asked for `system-screens` or for `system-screens-<name>`.
    /// - Parameter parts: What can also be asked for alone, as `system-screens-<name>-<part>`.
    init(_ name: String, _ bundle: String, parts: [String] = []) throws {
        let environment = ProcessInfo.processInfo.environment
        device = environment["RECORDING_DEVICE"] ?? "iphone"
        let suffix = device == "iphone" ? "" : "-" + device
        let asked = environment["RECORDING_ONLY"]?.split(separator: ",").map(String.init) ?? []
        let isAsked = asked.contains("system-screens" + suffix) || asked.contains("system-screens-\(name)\(suffix)")
        let askedParts = parts.filter { isAsked || asked.contains("system-screens-\(name)-\($0)\(suffix)") }
        try XCTSkipUnless(isAsked || !askedParts.isEmpty, "Only when somebody asks for it")
        self.parts = askedParts
        self.name = name
        self.bundle = bundle
        app = XCUIApplication(bundleIdentifier: bundle)
        folder = URL(filePath: try XCTUnwrap(environment["RECORDING_DIR"])).appending(path: "system-screens" + suffix)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    /// Opens an app that is not ours: what is missing there is no failure. A page that a question covers is one, because
    /// nothing of it is recorded. Skips the test on a simulator that does not have the app.
    static func start(
        _ name: String, _ bundle: String, _ test: XCTestCase, parts: [String] = []
    ) throws -> SystemApp {
        let system = try SystemApp(name, "com.apple." + bundle, parts: parts)
        test.continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        options.issueMatcher = { !$0.compactDescription.contains(isCovered) }
        XCTExpectFailure("The apps of iOS may look different", options: options)
        system.open()
        test.addTeardownBlock { @MainActor in goHome() }
        try XCTSkipIf(missing.contains(system.bundle), "\(system.device) has no \(system.bundle)")
        return system
    }

    /// The apps that this simulator turned out not to have.
    private static var missing: Set<String> = []
    private static var hasWaitedForApps = false

    /// Launches an app of iOS and says whether it is there, because not every simulator has every one. Only this tells:
    /// the files of a missing one are there all the same.
    static func launch(_ app: XCUIApplication, _ bundle: String) -> Bool {
        guard !missing.contains(bundle) else { return false }
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        return XCTExpectFailure("\(bundle) may be missing", options: options) {
            app.launch()
            if !isRunning(app), !hasWaitedForApps {
                // Just after its first start a simulator does not know its own apps yet.
                hasWaitedForApps = true
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 20))
                app.launch()
            }
            guard !isRunning(app) else { return true }
            missing.insert(bundle)
            print("NOT HERE \(bundle), on \(ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone")")
            return false
        }
    }

    private static func isRunning(_ app: XCUIApplication) -> Bool {
        app.state != .notRunning && app.state != .unknown
    }

    /// An app that opens while another one is in front gets a link back to it below the clock.
    static func goHome() {
        if XCUIDevice.shared.orientation == .landscapeLeft { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.press(.home)
        _ = XCUIApplication(bundleIdentifier: "com.apple.springboard").wait(for: .runningForeground, timeout: 10)
    }

    /// In light, as the phone is: the simulators do not turn dark for `XCUIDevice.shared.appearance`, and a picture that
    /// is called dark would show the light page. `PeopleScreenTests` turns the phone dark in Settings.
    /// - Parameter leavesWelcome: iOS shows the page with 「繼續」 until somebody taps that button.
    func open(largest: Bool = false, leavesWelcome: Bool = true) {
        app.terminate()
        Self.goHome()
        // The phone itself may still speak English. The app does what it is told.
        app.launchArguments = ["-AppleLanguages", "(zh-Hant-TW)", "-AppleLocale", "zh_TW"]
        if largest {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        guard Self.launch(app, bundle) else { return }
        pause(4)
        guard leavesWelcome else { return }
        for _ in 0..<3 {
            guard tap("繼續", "以後再說", "稍後再說", "稍後設定", "好", isNeeded: false) else { break }
        }
        toStart()
    }

    /// Where every walk through the app begins, whatever the one before it left open. An app that opens anywhere else
    /// than on its first page gets its way back here, not in its walks.
    private func toStart() {
        switch bundle {
        case "com.apple.Health": tap("UIA.Health.Tab.Summary", "摘要", isNeeded: false)
        case "com.apple.mobilesafari": openNewTab()
        default: break
        }
    }

    /// Health has more pages before its first one than any other app, some with a button of another name.
    func leaveWelcome() {
        for _ in 1...10 {
            guard tap("繼續", "下一步", "跳過", "略過", "完成", "Next", "Skip", isNeeded: false) else { return }
        }
    }

    /// Opens the app anew and taps the first thing with one of the names of every step. What is missing on one way does
    /// not end the others.
    func reach(_ way: [String]...) -> Bool {
        open()
        toFirstPage()
        return way.allSatisfy { tapBelow($0) }
    }

    /// Writes `<app>-<page>.png` and `.json`.
    /// - Parameters:
    ///   - isQuestion: The page is a question. Any other question covers what should be seen: the file is called
    ///     `<app>-<page>-covered` then, and the test fails.
    ///   - alsoTurned: On iPad the same page once more on its side, `<app>-<page>-turned`.
    func shoot(_ page: String, isQuestion: Bool = false, alsoTurned: Bool = false) {
        shootOnce(page, isQuestion: isQuestion)
        guard alsoTurned, device == "ipad" else { return }
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(2)
        shootOnce("\(page)-turned", isQuestion: isQuestion)
        XCUIDevice.shared.orientation = .portrait
        pause(1.5)
    }

    private func shootOnce(_ page: String, isQuestion: Bool) {
        clearQuestions()
        var page = page
        if !isQuestion, app.alerts.firstMatch.exists {
            XCTFail("\(name)-\(page) \(Self.isCovered) \(app.alerts.firstMatch.label)")
            page += "-covered"
        }
        keep(page, app)
    }

    private func keep(_ page: String, _ element: XCUIElement) {
        do {
            let screen: [String: Any] = [
                "id": "\(name)-\(page)",
                "screen": Self.list(app.window.frame),
                "system": try describe(element.snapshot()),
            ]
            let file = folder.appending(path: "\(name)-\(page)")
            try JSONSerialization.data(withJSONObject: screen, options: [.sortedKeys, .prettyPrinted])
                .write(to: file.appendingPathExtension("json"))
            try picture().write(to: file.appendingPathExtension("png"))
            print("SYSTEM \(name)-\(page)")
        } catch {
            print("SYSTEM \(name)-\(page) failed: \(error)")
        }
    }

    /// What is there only for a moment: pictures one after the other. Reading the elements would take too long.
    func shootAtOnce(_ page: String, count: Int = 6) {
        for number in 1...count {
            try? picture().write(to: folder.appending(path: "\(name)-\(page)-\(number).png"))
        }
    }

    /// The page from its top to its end, `<page>`, `<page>-2` …, and back to the top.
    func shootDown(_ page: String) {
        shoot(page)
        let top = places()
        for number in 2...8 {
            let before = places()
            app.window.swipeUp(velocity: .slow)
            pause(1)
            guard places() != before else { break }
            shoot("\(page)-\(number)")
        }
        // In short steps beside the rows, because a long one closes a sheet.
        let edge = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.025, dy: 0.4))
        for _ in 0..<20 where places() != top {
            edge.press(
                forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: 0, dy: 200)),
                withVelocity: .default, thenHoldForDuration: 0.1
            )
            pause(0.5)
        }
    }

    private func places() -> Data? {
        guard let screen = try? app.snapshot() else { return nil }
        return try? JSONSerialization.data(withJSONObject: describe(screen), options: .sortedKeys)
    }

    /// Taps the first thing with one of these labels or identifiers. What is missing says so, with a picture, and the
    /// walk goes on: these apps are not ours.
    @discardableResult
    func tap(_ names: String..., isNeeded: Bool = true) -> Bool { tap(names, isNeeded: isNeeded) }

    @discardableResult
    func tap(_ names: [String], isNeeded: Bool = true) -> Bool {
        guard let element = find(names) else {
            if isNeeded {
                print("SYSTEM \(name): there is no \(names)")
                shoot("without-\(names[0])")
            }
            return false
        }
        element.tap()
        pause(1.5)
        return true
    }

    /// The first thing with one of these labels, for a walk that goes on without it.
    func first(_ names: [String]) -> XCUIElement? { find(names) }

    /// Looks further down when it is not there.
    @discardableResult
    func tapBelow(_ names: String...) -> Bool { tapBelow(names) }

    @discardableResult
    func tapBelow(_ names: [String]) -> Bool {
        for time in 0..<6 {
            if let element = find(names) {
                element.tap()
                pause(1.5)
                return true
            }
            scrollDown(time)
            pause(0.7)
        }
        print("SYSTEM \(name): there is no \(names) further down")
        shoot("without-\(names[0])")
        return false
    }

    /// On a wide screen one column after the other: the middle of the screen belongs to only one of them.
    private func scrollDown(_ time: Int) {
        let window = app.window
        guard window.frame.width > 700 else { return window.swipeUp(velocity: .slow) }
        let side = time.isMultiple(of: 2) ? 0.65 : 0.15
        window.coordinate(withNormalizedOffset: CGVector(dx: side, dy: 0.75)).press(
            forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: side, dy: 0.35)),
            withVelocity: .default, thenHoldForDuration: 0.1
        )
    }

    /// The tabs have other names in every version, but not another order.
    @discardableResult
    func tapTab(_ index: Int) -> Bool {
        let tab = app.tabBars.buttons.element(boundBy: index)
        guard tab.exists, tab.isHittable else { return false }
        tab.tap()
        pause(2)
        return true
    }

    func switchOn(_ name: String) {
        let named = NSPredicate(format: "label == %@ OR label BEGINSWITH %@", name, name + "、")
        for _ in 0..<8 {
            let one = app.switches.matching(named).firstMatch
            if one.exists, one.isHittable {
                guard one.value as? String != "1" else { return }
                one.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
                pause(1.5)
                // Now and then the first tap does nothing. What comes over the page afterwards covers the switch.
                guard one.exists, one.isHittable else { return }
                continue
            }
            // A finger beside a popover would close it, and one on the keyboard scrolls nothing. At the largest text a whole
            // swipe passes a row by.
            let popover = app.popovers.firstMatch
            let finger = (popover.exists ? popover : app.window).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            finger.press(forDuration: 0.05, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -120)), withVelocity: .slow,
                         thenHoldForDuration: 0.1)
            pause(0.7)
        }
        print("SYSTEM \(name): there is no switch \(name)")
    }

    func write(_ text: String, in names: String...) {
        clearQuestions()
        for one in Self.inBothLanguages(names) {
            let named = NSPredicate(format: "label == %@ OR placeholderValue == %@ OR identifier == %@", one, one, one)
            for query in [app.textFields, app.textViews, app.searchFields] {
                let field = query.matching(named).firstMatch
                guard field.exists, field.isHittable else { continue }
                field.tap()
                pause(0.5)
                field.typeText(text)
                pause(0.7)
                return
            }
        }
        print("SYSTEM \(name): there is no field \(names)")
        shoot("without-\(names[0])")
    }

    func type(_ text: String) {
        guard app.keyboards.firstMatch.waitForExistence(timeout: 3) else {
            return print("SYSTEM \(name): no keyboard for \(text)")
        }
        app.typeText(text)
        pause(0.7)
    }

    /// The row that has this text somewhere.
    func row(_ text: String) -> XCUIElement? {
        clearQuestions()
        let named = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        for one in [app.cells.containing(named), app.cells.matching(named), app.buttons.matching(named)] {
            if one.firstMatch.exists { return one.firstMatch }
        }
        print("SYSTEM \(name): there is no row \(text)")
        return nil
    }

    /// What the calendar of iOS calls the day that is so many days from today.
    static func nameOfDay(_ days: Int) -> String {
        Date(timeIntervalSinceNow: 86_400 * TimeInterval(days))
            .formatted(.dateTime.month().day().locale(Locale(identifier: "zh_TW")))
    }

    /// Pulls a sheet down by its title.
    func pullDown() {
        app.pullDownSheet()
        pause(2)
    }

    /// Leaves a menu or a page of a form, whichever it is.
    func leavePage() {
        app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).tap()
        pause(1)
        let button = app.navigationBars.buttons["BackButton"].firstMatch
        guard button.exists, button.isHittable else { return }
        button.tap()
        pause(1.5)
    }

    /// A new tab in Safari, unless there is one: only there the bookmarks and the history are at the top. Past the last
    /// tab, a finger that pulls the address to the left opens a new one.
    func openNewTab() {
        for _ in 0..<3 where find(["瀏覽記錄"]) == nil && app.textFields.firstMatch.exists {
            let address = app.textFields.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            address.press(
                forDuration: 0.05, thenDragTo: address.withOffset(CGVector(dx: -180, dy: 0)), withVelocity: .fast,
                thenHoldForDuration: 0
            )
            pause(2)
        }
        guard find(["瀏覽記錄"]) == nil else { return }
        tap("TabOverviewButton", "標籤頁")
        tap("新增標籤頁", "新標籤頁", "New Tab", "New tab")
    }

    /// Some apps open the page that was there last.
    func toFirstPage() {
        for _ in 0..<4 where app.navigationBars.buttons["BackButton"].firstMatch.exists { back() }
    }

    func back() {
        let bar = app.navigationBars.buttons
        for one in ["BackButton", "返回"] where bar[one].firstMatch.exists {
            bar[one].firstMatch.tap()
            return pause(1.5)
        }
        app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        pause(1.5)
    }

    func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
    }

    /// iOS asks whether an app may see contacts or the place, also when another app is in front by now, and Reminders
    /// asks about iCloud whenever it likes. The question covers what is measured, so the answer is no.
    static func answerQuestions(in app: XCUIApplication? = nil) {
        let noes = ["不允許", "Don’t Allow", "Don't Allow", "以後再說", "稍後再說", "稍後設定", "Not Now"]
        for place in [XCUIApplication(bundleIdentifier: "com.apple.springboard"), app].compactMap({ $0 }) {
            for _ in 0..<3 {
                let answer = place.alerts.buttons.matching(NSPredicate(format: "label IN %@", noes)).firstMatch
                guard answer.exists else { break }
                answer.tap()
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            }
        }
    }

    /// The first question that iOS asks on the way through an app is also the picture of an alert: `<app>-alert`.
    private func clearQuestions() {
        if !FileManager.default.fileExists(atPath: folder.appending(path: "\(name)-alert.json").path) {
            let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            for place in [app, home] where place.alerts.firstMatch.exists {
                keep("alert", place.alerts.firstMatch)
                break
            }
        }
        Self.answerQuestions(in: app)
    }

    private static let isCovered = "is covered by"

    /// Asking for every name on its own takes seconds, so only those that are on the page are looked up.
    private func find(_ names: [String]) -> XCUIElement? {
        clearQuestions()
        guard let screen = try? app.snapshot() else { return nil }
        var words: Set<String> = []
        func collect(_ element: any XCUIElementSnapshot) {
            words.formUnion([element.label, element.identifier])
            element.children.forEach(collect)
        }
        collect(screen)
        for one in Self.inBothLanguages(names) where words.contains(one) {
            let named = NSPredicate(format: "label == %@ OR identifier == %@", one, one)
            for query in [app.buttons, app.cells, app.switches, app.staticTexts, app.otherElements] {
                let element = query.matching(named).firstMatch
                if element.exists, element.isHittable { return element }
            }
        }
        return nil
    }

    private static func inBothLanguages(_ names: [String]) -> [String] {
        names + names.compactMap { english[$0] }
    }

    private static let english = [
        // Every app
        "繼續": "Continue", "以後再說": "Not Now", "好": "OK", "完成": "Done", "取消": "Cancel", "關閉": "Close",
        "加入": "Add", "搜尋": "Search", "更多": "More", "選取": "Select", "編輯": "Edit", "日期": "Date",
        "繼續編輯": "Keep Editing", "附註": "Notes", "標題": "Title",
        // Settings
        "一般": "General", "關於本機": "About", "名稱": "Name", "輔助使用": "Accessibility", "地區": "Region",
        "顯示與文字大小": "Display & Text Size", "語言與地區": "Language & Region",
        // Contacts
        "姓氏": "Last name", "名字": "First name", "新增附註": "Add Note", "刪除聯絡人": "Delete Contact",
        // Reminders
        "新增列表": "Add List", "加入列表": "New List", "列表名稱": "List Name", "新增提醒事項": "New Reminder",
        "選取提醒事項": "Select Reminders", "編輯詳細資訊": "Edit Details", "詳細資訊": "Details", "縮排": "Indent",
        "加入附註": "Add Note", "製作智慧型列表": "Make into Smart List", "智慧型列表": "Smart List",
        // Calendar
        "加入行程": "Add Event", "新增行程": "New Event", "重複": "Repeat", "永不": "Never", "提示": "Alert",
        "10分鐘前": "10 minutes before",
        // Files
        "瀏覽": "Browse", "我的iPhone": "On My iPhone", "我的iPad": "On My iPad", "新增檔案夾": "New Folder",
    ]

    /// The picture of a turned device is stored on its side. `XCUIScreen.main` is the display of an iPhone Duo that is on.
    /// Before Xcode 27.3 it was always the outer one.
    private func picture() -> Data {
        let (width, height) = (app.window.frame.width, app.window.frame.height)
        let main = XCUIScreen.main.screenshot()
        guard device == "duo" || width > height else { return main.pngRepresentation }
        let isOther = device == "duo" && abs(main.image.size.width - width) > 1
        let image = (isOther ? XCUIScreen.screens.last?.screenshot() : nil)?.image ?? main.image
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: image.size, format: format).pngData { _ in image.draw(at: .zero) }
    }

    private func describe(_ element: any XCUIElementSnapshot) -> [String: Any] {
        var result: [String: Any] = [
            "type": Self.names[element.elementType] ?? "Other",
            "frame": Self.list(element.frame),
        ]
        if !element.label.isEmpty { result["label"] = element.label }
        if !element.identifier.isEmpty { result["identifier"] = element.identifier }
        if let value = element.value as? String, !value.isEmpty { result["value"] = value }
        if element.isSelected { result["isSelected"] = true }
        if !element.isEnabled { result["isEnabled"] = false }
        if element.elementType != .keyboard, !element.children.isEmpty {
            result["children"] = element.children.map(describe)
        }
        return result
    }

    private static func list(_ rect: CGRect) -> [Double] {
        // What is nowhere is infinitely far away, or almost: a thousand times that is. JSON has no such number.
        [rect.minX, rect.minY, rect.width, rect.height].map { place in
            let rounded = (Double(place) * 1000).rounded() / 1000
            return rounded.isFinite ? rounded : 0
        }
    }

    /// The names that a recording of ours uses.
    private static let names: [XCUIElement.ElementType: String] = [
        .application: "Application", .window: "Window", .sheet: "Sheet", .alert: "Alert", .button: "Button",
        .navigationBar: "NavigationBar", .tabBar: "TabBar", .toolbar: "Toolbar", .keyboard: "Keyboard",
        .staticText: "Text", .image: "Image", .cell: "Cell", .collectionView: "List", .table: "List",
        .scrollView: "ScrollView", .searchField: "SearchField", .textField: "TextField", .textView: "TextEditor",
        .switch: "Toggle", .toggle: "Toggle", .segmentedControl: "SegmentedControl", .menu: "Menu",
        .menuItem: "MenuItem", .popover: "Popover",
    ]
}
