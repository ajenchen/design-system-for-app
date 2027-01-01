import SpecRecorderTesting
import XCTest

/// What Apple's apps show where something did not load: on a whole page, in a part of a page that shows the rest, and
/// in the place of a picture. Either no server answers, or the phone has no connection at all. `ContentStateRow`,
/// `LoadMoreRow` and `Photo` are compared with it. Only `ios-now.yml` can cut the network: scripts/ios/network.sh.
///
///     Record now: system-screens-unreachable-shortcuts,system-screens-unreachable-news
///     Record now: system-screens-offline-shortcuts,system-screens-offline-news
@MainActor
final class OfflineScreenTests: XCTestCase {
    private enum Loss: String {
        case unreachable = "off", offline = "none"
    }

    override func tearDown() async throws { try? network("on") }

    func testShortcuts() throws {
        try walk("shortcuts", "shortcuts") { shortcuts, loss in
            let gallery = ["捷徑資料庫", "捷徑中心", "Gallery"]
            shortcuts.toFirstPage()
            shortcuts.tap(gallery)
            shortcuts.pause(20)
            shortcuts.shoot("gallery")
            try network("on")
            shortcuts.open()
            shortcuts.toFirstPage()
            shortcuts.tap(gallery)
            shortcuts.pause(10)
            shortcuts.shoot("gallery-loaded")
            try network(loss.rawValue)
            shoot("gallery-below", of: shortcuts, times: 2)
            shortcuts.tap(["顯示全部", "查看全部", "檢視全部", "See All"], isNeeded: false)
            shortcuts.pause(15)
            shortcuts.shoot("category")
        }
    }

    /// In Taiwan News only shows a spinner, so it is told that it is somewhere else.
    func testNews() throws {
        try walk("news", "news") { news, loss in
            @MainActor func open() {
                news.app.terminate()
                news.app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
                news.app.launch()
                news.pause(6)
                for _ in 0..<3 {
                    guard news.tap("Continue", "Get Started", "Not Now", "Maybe Later", isNeeded: false) else { break }
                }
                news.pause(20)
            }
            open()
            news.shoot("start")
            for tab in 1...4 where news.tapTab(tab) {
                news.pause(10)
                news.shoot("tab-\(tab)")
            }
            try network("on")
            open()
            news.shoot("start-loaded")
            try network(loss.rawValue)
            shoot("start-below", of: news, times: 3)
            for _ in 0..<25 { news.app.window.swipeUp(velocity: .fast) }
            news.pause(15)
            news.shoot("start-end")
            for tab in 1...4 where news.tapTab(tab) {
                news.pause(12)
                news.shoot("tab-\(tab)-after", isQuestion: tab == 4)
            }
            // Does the page come by itself once there is a network?
            SystemApp.answerQuestions(in: news.app)
            news.tap("OK", isNeeded: false)
            news.tapTab(2)
            news.pause(5)
            try network("on")
            news.pause(30)
            news.shoot("tab-2-on-again")
        }
    }

    /// The photos of a place come within two seconds, so the network goes at once, at three places. The first one, with
    /// the network, is for the questions that Maps asks.
    func testMaps() throws {
        try walk("maps", "Maps") { maps, loss in
            @MainActor func search(_ place: String) {
                maps.write("\(place)\n", in: "搜尋地圖", "搜尋", "Search Maps", "MapsSearchTextField")
            }
            maps.pause(10)
            maps.shoot("start")
            search("Apple Park")
            maps.pause(20)
            maps.shoot("search")
            try network("on")
            maps.pause(30)
            maps.shoot("search-on-again")
            maps.open()
            search("Ferry Building")
            maps.pause(15)
            SystemApp.answerQuestions(in: maps.app)
            maps.tap("稍後再說", "Not Now", isNeeded: false)
            for (page, place, delay) in [
                ("1", "Golden Gate Bridge", 0), ("2", "Griffith Observatory", 0.4), ("3", "Space Needle", 0.8),
            ] {
                try network("on")
                maps.open()
                search(place)
                maps.pause(delay)
                try network(loss.rawValue)
                maps.shootAtOnce("place-\(page)", count: 2)
                maps.pause(20)
                maps.shoot("place-\(page)-later")
                shoot("place-\(page)-below", of: maps, times: 2)
            }
            try network("on")
            maps.pause(15)
            maps.shoot("on-again")
            maps.open()
            try network(loss.rawValue)
            if maps.tap("瀏覽指南", "探索指南", "指南", "城市指南", isNeeded: false) {
                maps.pause(20)
                maps.shoot("guides")
            }
        }
    }

    /// Lists of things that iOS can fetch: dictionaries, fonts and voices.
    func testSettings() throws {
        try walk("settings", "Preferences") { settings, _ in
            settings.tapBelow("一般", "com.apple.settings.general")
            settings.tapBelow("辭典")
            settings.pause(10)
            settings.shoot("dictionaries")
            settings.app.cells.element(boundBy: 1).tap()
            settings.pause(15)
            settings.shoot("dictionary-tapped", isQuestion: true)
            settings.tap("好", isNeeded: false)
            settings.back()
            settings.tapBelow("字體")
            settings.pause(5)
            settings.shoot("fonts")
            settings.open()
            settings.tapBelow("輔助使用", "com.apple.settings.accessibility")
            settings.tapBelow("語音內容")
            settings.tapBelow("聲音")
            settings.pause(15)
            settings.shoot("voices")
            settings.tapBelow("中文", "英文")
            settings.pause(15)
            settings.shoot("voices-language")
            settings.app.cells.firstMatch.tap()
            settings.pause(10)
            settings.shoot("voices-one")
            if settings.tap("下載", "取得", "Download", isNeeded: false) {
                settings.pause(15)
                settings.shoot("voice-tapped", isQuestion: true)
            }
        }
    }

    func testCalendar() throws {
        try walk("calendar", "mobilecal") { calendar, _ in
            calendar.tap("行事曆", "calendars-button", "Calendars")
            calendar.shoot("calendars")
            calendar.tap("加入行事曆", "加入", "Add Calendar")
            calendar.shoot("add")
            calendar.tap("加入訂閱行事曆", "新增訂閱行事曆", "Add Subscription Calendar")
            calendar.type("https://example.com/workshops.ics\n")
            calendar.tap("訂閱", "Subscribe", isNeeded: false)
            calendar.pause(20)
            calendar.shoot("subscription", isQuestion: true)
        }
    }

    /// Nothing listens there, so this is what a server that cannot be reached looks like, however the network is.
    func testFiles() throws {
        try walk("files", "DocumentsApp") { files, _ in
            files.tapTab(2)
            files.tap("更多", "More")
            files.tap("連接伺服器", "Connect to Server")
            files.pause(1)
            files.type("127.0.0.1\n")
            files.tap("連接", "連線", "下一步", "Connect", isNeeded: false)
            files.pause(20)
            files.shoot("server", isQuestion: true)
        }
    }

    /// Last a page whose pictures are missing or never answer: scripts/ios/network.py has it.
    func testSafari() throws {
        try walk("safari", "mobilesafari") { safari, _ in
            safari.pause(5)
            safari.shoot("start")
            safari.app.open(try XCTUnwrap(URL(string: "https://www.apple.com/tw/")))
            safari.pause(20)
            safari.shoot("page")
            safari.app.open(try XCTUnwrap(URL(string: "http://localhost:8898/")))
            safari.pause(8)
            safari.shoot("pictures")
            shoot("pictures-below", of: safari, times: 1)
        }
    }

    func testHealth() throws {
        try walk("health", "Health") { health, _ in
            health.leaveWelcome()
            for tab in 0...2 where health.tapTab(tab) {
                health.pause(10)
                health.shoot("tab-\(tab)")
            }
            health.tapBelow("心臟", "Heart")
            health.pause(10)
            shoot("topic", of: health, times: 3)
        }
    }

    func testFitness() throws {
        try walk("fitness", "Fitness") { fitness, _ in
            fitness.leaveWelcome()
            for tab in 0...3 where fitness.tapTab(tab) {
                fitness.pause(12)
                fitness.shoot("tab-\(tab)")
            }
        }
    }

    func testWallet() throws {
        try walk("wallet", "Passbook") { wallet, _ in
            wallet.shoot("start")
            wallet.tap("加入", "加入卡片", "Add")
            wallet.pause(15)
            wallet.shoot("add", isQuestion: true)
            if wallet.tap("交通卡", "簽帳金融卡或信用卡", "信用卡或金融卡", "Transit Card", isNeeded: false) {
                wallet.pause(20)
                wallet.shoot("kind", isQuestion: true)
            }
        }
    }

    /// The picture of a link, and what did not arrive.
    func testMessages() throws {
        try walk("messages", "MobileSMS") { messages, _ in
            messages.toFirstPage()
            messages.app.cells.firstMatch.tap()
            messages.pause(2)
            messages.write("https://www.apple.com/iphone/", in: "messageBodyField", "訊息", "iMessage")
            messages.type(" ")
            messages.pause(10)
            messages.shoot("link")
            messages.tap("傳送", "sendButton", "Send")
            messages.pause(15)
            messages.shoot("link-sent")
        }
    }

    /// Apps that not every simulator has.
    func testOthers() throws {
        for (page, bundle) in [
            ("games", "games"), ("journal", "journal"), ("passwords", "Passwords"), ("tips", "tips"), ("tv", "tv"),
            ("watch", "Bridge"), ("translate", "Translate"), ("weather", "weather"), ("home", "Home"),
        ] {
            try walk("others", bundle) { other, _ in
                guard other.app.state == .runningForeground else { return }
                other.leaveWelcome()
                other.pause(15)
                other.shoot(page)
                for tab in 1...3 where other.tapTab(tab) {
                    other.pause(10)
                    other.shoot("\(page)-\(tab)")
                }
            }
        }
    }

    /// Ours, not Apple's. 離線 stays below the title while there is no network, and the page loads by itself as soon as
    /// there is one again. A network that was there all the time was not what was missing.
    func testLoadsWhenNetworkIsBack() throws {
        _ = try SystemApp("offline-own", "com.apple.none")
        let recorder = try ScreenRecorder("contentstate-kept-measured", scene: "ContentState/kept")
        let app = recorder.app
        let line = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '離線'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        XCTAssertFalse(line.waitForNonExistence(timeout: 8), "The network was there")
        try network(Loss.offline.rawValue)
        XCTAssertFalse(line.waitForNonExistence(timeout: 8), "There is none")
        try network("on")
        XCTAssertTrue(line.waitForNonExistence(timeout: 60), "It is back")

        // So does a page with nothing on it.
        try recorder.restart(scene: "ContentState/offline")
        let nothing = app.staticTexts["沒有網際網路連線"].firstMatch
        XCTAssertTrue(nothing.waitForExistence(timeout: 10))
        try network(Loss.offline.rawValue)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 5))
        try network("on")
        XCTAssertTrue(nothing.waitForNonExistence(timeout: 60), "The page is back")

        // So does a photo that failed without a network.
        try recorder.restart(scene: "Photo/late")
        let photo = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND value == %@", "東館的工具牆", "無法載入照片")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        app.buttons["連上網路"].firstMatch.tap()
        XCTAssertFalse(photo.waitForNonExistence(timeout: 5), "The network was there")
        try network(Loss.offline.rawValue)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 5))
        try network("on")
        XCTAssertTrue(photo.waitForNonExistence(timeout: 60), "The photo is back")
        XCTAssertTrue(app.descendants(matching: .any)["東館的工具牆"].firstMatch.exists, "It is shown")
        print("recorded system-screens-offline-own")
    }

    /// The network comes back while somebody reads another page. The list below it has loaded when they are back.
    func testLoadsAfterAnotherPage() throws {
        _ = try SystemApp("offline-own", "com.apple.none")
        let app = try ScreenRecorder("contentstate-kept-page", scene: "ContentState/kept").app
        let line = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '離線'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        try network(Loss.offline.rawValue)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 5))
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", "三腳架")).firstMatch.tap()
        XCTAssertTrue(app.buttons["借用"].firstMatch.waitForExistence(timeout: 10), "The page")
        try network("on")
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 5))
        app.back.tap()
        XCTAssertTrue(app.buttons["借用"].firstMatch.waitForNonExistence(timeout: 10), "The list is on top")
        XCTAssertTrue(line.waitForNonExistence(timeout: 20), "It has loaded")
    }

    // MARK: The network

    /// The network is gone before the app opens, so nothing is left from an earlier visit.
    private func walk(_ name: String, _ bundle: String, _ steps: @MainActor (SystemApp, Loss) throws -> Void) throws {
        var isAsked = false
        // The checks read the names of the pictures here.
        for (loss, what) in [(Loss.unreachable, "unreachable"), (.offline, "offline")] {
            do { _ = try SystemApp("\(what)-\(name)", "com.apple." + bundle) } catch is XCTSkip { continue }
            isAsked = true
            try network(loss.rawValue)
            try steps(SystemApp.start("\(what)-\(name)", bundle, self), loss)
            try network("on")
            print("recorded system-screens-\(what)-\(name)")
        }
        try XCTSkipUnless(isAsked, "Only when somebody asks for it")
    }

    /// Asks the Mac, and waits until it has done so.
    private func network(_ word: String) throws {
        let recordings = try XCTUnwrap(ProcessInfo.processInfo.environment["RECORDING_DIR"])
        let build = URL(filePath: recordings).deletingLastPathComponent()
        let state = build.appending(path: "network-is")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: state.path), "Nobody can cut the network here")
        try Data(word.utf8).write(to: build.appending(path: "network"), options: .atomic)
        for _ in 0..<300 {
            if (try? String(contentsOf: state, encoding: .utf8)) == word { return print("NETWORK \(word)") }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        }
        XCTFail("The network is not \(word)")
    }

    private func shoot(_ page: String, of system: SystemApp, times: Int) {
        for number in 1...times {
            system.app.window.swipeUp()
            system.pause(8)
            system.shoot("\(page)-\(number)")
        }
    }
}
