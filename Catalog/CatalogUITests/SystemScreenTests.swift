import XCTest

/// Whole screens of Apple's own apps, with the frame of everything on them. Our screens are compared with these where a
/// list of iOS alone (`IOSLayout`) does not answer how a page is put together, and what happens after a tap.
///
///     Record now: system-screens on iphone ipad
///     Record now: system-screens-contacts,system-screens-files
@MainActor
final class SystemScreenTests: XCTestCase {
    func testSettings() throws {
        let settings = try SystemApp.start("settings", "Preferences", self)
        settings.shoot("root")
        settings.tapBelow("輔助使用", "com.apple.settings.accessibility")
        settings.shoot("accessibility")
        settings.tapBelow("顯示與文字大小")
        settings.shoot("text-size")
        settings.open()
        settings.tapBelow("一般", "com.apple.settings.general")
        settings.shoot("general")
        settings.tapBelow("關於本機")
        settings.shoot("about")
        settings.back()
        settings.tapBelow("語言與地區")
        settings.shoot("language")
        settings.tapBelow("地區")
        settings.shoot("region")
        for page in ["root", "accessibility"] {
            if page == "root" { settings.open(largest: true) } else { settings.tapBelow("輔助使用") }
            settings.shoot("\(page)-largest")
        }
        print("recorded system-screens-settings")
    }

    func testContacts() throws {
        let contacts = try SystemApp.start("contacts", "MobileAddressBook", self)
        contacts.shoot("list")
        contacts.tap("加入", "新增聯絡人", "新增", "add")
        contacts.shoot("new")
        contacts.write("陳", in: "姓氏", "Last name")
        contacts.write("小禾", in: "名字", "First name")
        contacts.shoot("new-filled")
        contacts.tap("完成", "儲存")
        // Which page is there now: the card or the list?
        contacts.shoot("new-saved")
        contacts.tap("編輯", isNeeded: false)
        contacts.shoot("edit")
        contacts.tapBelow("附註", "新增附註")
        contacts.type(["第一行：木工坊的老師", "第二行：週六上午在", "第三行：下雨改在教室", "第四行：可以借梯子", "第五行：電話打不通就留言"]
            .joined(separator: "\n"))
        contacts.shoot("edit-note")
        contacts.tap("取消")
        contacts.shoot("edit-discard", isQuestion: true)
        contacts.tap("繼續編輯", isNeeded: false)
        contacts.tap("完成", "儲存")
        contacts.shoot("card")
        contacts.app.window.swipeUp()
        contacts.shoot("card-below")
        contacts.tap("編輯", isNeeded: false)
        if contacts.tapBelow("刪除聯絡人") { contacts.shoot("delete", isQuestion: true) }
        contacts.open()
        contacts.write("陳", in: "搜尋")
        contacts.shoot("search")
        contacts.open()
        contacts.write("zzz", in: "搜尋")
        contacts.shoot("search-nothing")
        contacts.open()
        contacts.back()
        contacts.shoot("lists")
        // Contacts opens the page that was there last.
        contacts.row("所有")?.tap()
        contacts.open(largest: true)
        contacts.shoot("list-largest")
        print("recorded system-screens-contacts")
    }

    func testReminders() throws {
        let reminders = try SystemApp.start("reminders", "reminders", self)
        reminders.toFirstPage()
        reminders.shoot("root")
        makeList("木工坊", in: reminders)
        reminders.shoot("empty")
        fill(reminders)
        reminders.shoot("list")
        reminders.tap("更多", "顯示更多")
        reminders.shoot("menu")
        reminders.tap("選取提醒事項", "選取")
        reminders.shoot("select")
        reminders.row("量長度")?.tap()
        reminders.pause(1)
        reminders.shoot("selected")
        reminders.tap("完成")
        reminders.row("買木料")?.tap()
        reminders.pause(1)
        reminders.tap("編輯詳細資訊", "詳細資訊", "資訊")
        reminders.shoot("details")
        reminders.tap("取消", "關閉", "完成")
        for name in ["量長度", "還工具"] {
            reminders.row(name)?.swipeRight()
            reminders.pause(1)
            reminders.shoot(name == "量長度" ? "swipe-right" : "swipe-right-again")
            reminders.tap("縮排", "縮排提醒事項")
        }
        reminders.shoot("subtasks")
        reminders.open(largest: true)
        reminders.toFirstPage()
        reminders.shoot("root-largest")
        reminders.tapBelow("木工坊")
        reminders.shoot("list-largest")
        reminders.open()
        reminders.toFirstPage()
        reminders.tap("新增列表", "加入列表")
        reminders.shoot("new-list")
        if reminders.tap("製作智慧型列表", "智慧型列表", "標準", "列表類型") {
            reminders.tap("智慧型列表", isNeeded: false)
            reminders.shoot("smart-list")
            if reminders.tapBelow("標籤") { reminders.shoot("smart-list-tags") }
        }
        print("recorded system-screens-reminders")
    }

    /// What asks before something goes that was chosen in the more-menu of its page, and where the question stands.
    func testDeletingFromMenu() throws {
        let reminders = try SystemApp.start("deleting-reminders", "reminders", self)
        reminders.toFirstPage()
        makeList("木工坊", in: reminders)
        reminders.tap("新增提醒事項", "新的提醒事項")
        reminders.type("買木料")
        reminders.tap("完成", isNeeded: false)
        reminders.tap("更多", "顯示更多")
        reminders.shoot("menu")
        reminders.tap("刪除列表", "Delete List")
        reminders.pause(1)
        reminders.shoot("question", isQuestion: true)
        print("recorded system-screens-deleting-reminders")
    }

    private func makeList(_ name: String, in reminders: SystemApp) {
        reminders.tap("新增列表", "加入列表")
        reminders.write(name, in: "列表名稱")
        reminders.tap("完成")
        reminders.pause(1)
        reminders.tap(name, isNeeded: false)
    }

    private func fill(_ reminders: SystemApp) {
        reminders.tap("新增提醒事項", "新的提醒事項")
        reminders.type("買木料\n")
        reminders.type("把東館櫃台後面那三塊長的松木搬到木工坊，靠牆放好，再量一次每一塊的長度和寬度，寫在牆上的表格裡，明天上課要用\n")
        reminders.type("量長度\n")
        reminders.type("還工具")
        reminders.write("鋸子兩把、砂紙一包", in: "加入附註", "附註", "新增附註")
        reminders.shoot("writing")
        reminders.tap("完成")
        date("量長度", in: reminders)
        date("還工具", daysAgo: 1, in: reminders)
    }

    /// Switching the date on chooses today.
    private func date(_ title: String, daysAgo: Int = 0, in reminders: SystemApp) {
        reminders.row(title)?.tap()
        reminders.pause(1)
        reminders.tap("編輯詳細資訊", "詳細資訊", "資訊")
        reminders.tap("日期")
        if daysAgo > 0 {
            let format = Date.FormatStyle.dateTime.month().day().locale(Locale(identifier: "zh_TW"))
            let day = Date(timeIntervalSinceNow: -86_400 * TimeInterval(daysAgo)).formatted(format)
            let button = reminders.app.buttons.matching(NSPredicate(format: "label CONTAINS %@", day)).firstMatch
            // On the first of a month it stands on the page before.
            if !button.exists { reminders.tap("上個月") }
            button.tap()
        }
        reminders.shoot("details-date-\(daysAgo)")
        // The page about notifications stands in front of the form the first time.
        if reminders.tap("繼續", isNeeded: false) {
            reminders.pause(2)
            SystemApp.answerQuestions(in: reminders.app)
            reminders.pause(1)
        }
        if daysAgo > 0 { reminders.shoot("details-dated") }
        reminders.tap("完成")
    }

    func testCalendar() throws {
        let calendar = try SystemApp.start("calendar", "mobilecal", self)
        calendar.shoot("root")
        calendar.tap("加入行程", "新增行程", "加入", "新增", "add-plus-button")
        calendar.shoot("new")
        calendar.write("木工入門", in: "標題")
        calendar.tap("取消")
        calendar.shoot("new-discard", isQuestion: true)
        calendar.tap("繼續編輯", isNeeded: false)
        if calendar.tapBelow("重複") { calendar.shoot("repeat") }
        // A menu or a page, whichever it is.
        calendar.tap("永不", isNeeded: false)
        if calendar.tapBelow("提示") {
            calendar.shoot("alert")
            calendar.tap("10分鐘前", "10 分鐘前", "行程發生時", isNeeded: false)
        }
        if calendar.tapBelow("附註") {
            calendar.type("第一行：帶圍裙\n第二行：東館木工坊\n第三行：九點半開門\n第四行：午餐自備\n第五行：下課一起打掃")
            calendar.shoot("new-notes")
        }
        calendar.tap("加入", "完成", "add-plus-button")
        calendar.shoot("saved")
        calendar.row("木工入門")?.tap()
        calendar.pause(2)
        calendar.shoot("event")
        calendar.open(largest: true)
        calendar.tap("加入行程", "新增行程", "加入", "新增", "add-plus-button")
        calendar.shoot("new-largest")
        print("recorded system-screens-calendar")
    }

    func testFiles() throws {
        let files = try SystemApp.start("files", "DocumentsApp", self)
        files.shoot("root")
        files.tap("瀏覽", isNeeded: false)
        files.tap("我的iPhone", "我的iPad", "DOC.sidebar.item.我的iPhone", isNeeded: false)
        files.shoot("place")
        for name in ["照片", "表格"] {
            files.tap("更多", "more")
            files.shoot("menu")
            files.tap("新增檔案夾")
            files.type("\(name)\n")
            files.pause(1)
        }
        files.shoot("folders")
        files.tap("更多", "more")
        files.tap("選取")
        files.shoot("select")
        files.row("表格")?.tap()
        files.shoot("selected")
        files.tap("完成")
        files.row("照片")?.tap()
        files.pause(2)
        files.shoot("empty")
        // Does the title open a menu, also while it is large?
        files.tap("照片")
        files.shoot("title-menu")
        files.open()
        files.write("表", in: "搜尋")
        files.shoot("search")
        // What a long press on one thing offers.
        files.open()
        files.row("照片")?.press(forDuration: 1.5)
        files.pause(1)
        files.shoot("hold")
        print("recorded system-screens-files")
    }

    /// The button with the filters of the library, before and after one of them is on.
    func testPhotos() throws {
        let photos = try SystemApp.start("photos", "mobileslideshow", self)
        photos.pause(5)
        photos.tap("圖庫", "Library", isNeeded: false)
        photos.shoot("library")
        photos.tap("排序和過濾", "過濾", "過濾條件", "Sort and Filter", "Filter")
        photos.shoot("menu")
        photos.tap("過濾條件", "過濾", "Filter", isNeeded: false)
        photos.shoot("filters")
        photos.tap("喜好項目", "照片", "Favorites", "Photos")
        photos.shoot("filtered")
        // The menu stays open in some versions.
        photos.leavePage()
        photos.shoot("filtered-list")
        print("recorded system-screens-photos")
    }
}
