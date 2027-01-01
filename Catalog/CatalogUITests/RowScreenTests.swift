import XCTest

/// Rows and heads of pages in Apple's own apps that `SystemScreenTests` does not pass: the dot of what is not read,
/// tags and a priority, what stands where there is no value. `ItemRow` and `ItemHeader` follow them.
///
///     Record now: system-screens-messages,system-screens-tags on iphone ipad
@MainActor
final class RowScreenTests: XCTestCase {
    func testMessages() throws {
        let messages = try SystemApp.start("messages", "MobileSMS", self)
        messages.shoot("list")
        for side in ["right", "left"] {
            let row = messages.app.cells.firstMatch
            guard row.exists else { break }
            if side == "right" { row.swipeRight() } else { row.swipeLeft() }
            messages.pause(1)
            messages.shoot("swipe-\(side)")
            if messages.tap("未讀", "標示為未讀", "Mark as Unread", isNeeded: false) { break }
            messages.app.navigationBars.firstMatch.tap()
            messages.pause(1)
        }
        messages.shoot("unread")
        // Where the question stands when it comes from a row that was swiped.
        messages.app.cells.firstMatch.swipeLeft()
        messages.pause(1)
        messages.shoot("swipe-left")
        messages.tap("刪除", "Delete", isNeeded: false)
        messages.pause(1)
        messages.shoot("swipe-delete", isQuestion: true)
        print("recorded system-screens-messages")
    }

    func testTags() throws {
        let reminders = try SystemApp.start("tags", "reminders", self)
        reminders.toFirstPage()
        reminders.tap("新增列表", "加入列表")
        reminders.write("標籤", in: "列表名稱")
        reminders.tap("完成")
        reminders.pause(1)
        reminders.tap("標籤", isNeeded: false)
        reminders.tap("新增提醒事項", "新的提醒事項")
        reminders.type("檢查梯子的橡膠腳墊 #木工坊 #東館櫃台 #本週要還 #缺零件 #需要兩個人 ")
        reminders.shoot("writing")
        reminders.write("左邊那一塊已經裂開了", in: "加入附註", "附註", "新增附註")
        reminders.tap("完成")
        reminders.shoot("list")
        // A real importance and a real tag: what is typed into the name stays black there.
        reminders.app.cells.firstMatch.tap()
        reminders.pause(1)
        reminders.tap("編輯詳細資訊", "詳細資訊", "資訊")
        reminders.pause(1)
        if reminders.tapBelow("重要性", "優先順序") {
            reminders.shoot("importance-menu")
            reminders.tap("高")
        }
        reminders.shoot("importance-details")
        reminders.tap("完成")
        reminders.pause(1)
        reminders.shoot("importance")
        // The first page shows all the tags together, below the lists.
        reminders.open()
        reminders.app.window.swipeUp()
        reminders.pause(1)
        reminders.shoot("root")
        print("recorded system-screens-tags")
    }

    /// The columns of the list in Files on an iPad: how many of them are left with the largest text? And the row of a file,
    /// when `testFileOfEvent` has downloaded one.
    func testColumnsInFiles() throws {
        let files = try SystemApp.start("files-columns", "DocumentsApp", self)
        for look in ["standard", "largest"] {
            if look == "largest" { files.open(largest: true) }
            files.tap("瀏覽", isNeeded: false)
            files.tap("我的iPad", "我的iPhone", "DOC.sidebar.item.我的iPad", isNeeded: false)
            if look == "standard" {
                for name in ["照片", "表格"] {
                    files.tap("更多", "more")
                    files.tap("新增檔案夾")
                    files.type("\(name)\n")
                    files.pause(1)
                }
                files.tap("更多", "more")
                files.tap("列表")
                files.pause(1)
            }
            files.shoot(look)
        }
        files.open(largest: false)
        if files.tap("Downloads", "下載項目", isNeeded: false) { files.shoot("downloads") }
        print("recorded system-screens-files-columns")
    }

    func testHealth() throws {
        let health = try SystemApp.start("health", "Health", self)
        for step in 1...5 {
            guard health.tap("下一步", "跳過", "略過", "完成", "Next", "Skip", "Done", isNeeded: false) else { break }
            health.shoot("start-\(step)")
        }
        health.shoot("root")
        health.tap("個人檔案", "描述檔", "帳號", "Profile")
        health.shoot("profile")
        health.tap("健康詳細資訊", "健康詳細資料", "Health Details")
        health.shoot("details")
        print("recorded system-screens-health")
    }

    func testMaps() throws {
        let maps = try SystemApp.start("maps", "Maps", self)
        maps.shoot("root")
        maps.write("Apple Park\n", in: "搜尋地圖", "搜尋", "Search Maps", "MapsSearchTextField")
        maps.pause(8)
        // The first search brings a page that asks about notifications.
        maps.tap("稍後再說", isNeeded: false)
        maps.shoot("place")
        print("recorded system-screens-maps")
    }
}
