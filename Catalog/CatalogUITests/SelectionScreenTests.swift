import XCTest

/// How people choose from a long list in Apple's own apps: the folders of Files to move something to, those of a
/// bookmark in Safari, and the languages of Settings. `SelectionList` follows them.
///
///     Record now: system-screens-files-move,system-screens-bookmark-folder,system-screens-long-lists on iphone
@MainActor
final class SelectionScreenTests: XCTestCase {
    func testFoldersOfFiles() throws {
        let files = try SystemApp.start("files-move", "DocumentsApp", self)
        files.tap("瀏覽", isNeeded: false)
        files.tap("我的iPhone", "我的iPad", "DOC.sidebar.item.我的iPhone", isNeeded: false)
        for name in ["木工坊", "攝影棚", "借用單"] {
            files.tap("更多", "more")
            files.tap("新增檔案夾")
            files.type("\(name)\n")
            files.pause(1)
        }
        files.row("借用單")?.press(forDuration: 1.2)
        files.pause(1.5)
        files.shoot("menu")
        files.tap("移動", "搬移", "移動⋯", "搬移⋯", "Move")
        files.shoot("folders")
        files.tap("木工坊", "木工坊, 檔案夾", isNeeded: false)
        files.row("木工坊")?.tap()
        files.pause(2)
        files.shoot("inside")

        // Something that lies in a folder: whether the way to that folder is open from the start.
        files.tap("取消", "Cancel")
        files.row("木工坊")?.tap()
        files.tap("更多", "more")
        files.tap("新增檔案夾")
        files.type("夾具\n")
        files.pause(1)
        files.row("夾具")?.press(forDuration: 1.2)
        files.pause(1.5)
        files.tap("移動", "搬移", "移動⋯", "搬移⋯", "Move")
        files.shoot("nested")
        print("recorded system-screens-files-move")
    }

    /// The folder of a bookmark, chosen from folders in folders.
    func testFolderOfABookmark() throws {
        let safari = try SystemApp.start("bookmark-folder", "mobilesafari", self)
        safari.tap("更多", "更多選單", "MoreMenuButton", "顯示更多")
        safari.tap("書籤", "所有書籤", "BookmarksButton")
        for name in ["工作坊", "春季"] {
            safari.tap("更多", "More")
            safari.shoot("menu")
            safari.tap("新增檔案夾", "新增資料夾", "New Folder")
            safari.type(name)
            if name == "春季" { chooseFolder(safari, "工作坊") }
            safari.tap("儲存", "完成", "Save", "Done")
        }
        safari.tap("更多", "More")
        safari.tap("新增檔案夾")
        safari.type("星空觀察")
        chooseFolder(safari, "春季")
        print("recorded system-screens-bookmark-folder")
    }

    /// From the page of a folder: 「位置」 has one row that opens the folders.
    private func chooseFolder(_ safari: SystemApp, _ name: String) {
        safari.shoot("page")
        safari.row("書籤")?.tap()
        safari.pause(2)
        safari.shoot("places-\(name)")
        safari.row(name)?.tap()
        safari.pause(2)
        safari.shoot("chosen-\(name)")
    }

    /// Languages: those of the system, and all the others.
    func testLongListsOfSettings() throws {
        let settings = try SystemApp.start("long-lists", "Preferences", self)
        settings.toFirstPage()
        settings.tapBelow("一般")
        settings.tapBelow("語言與地區")
        settings.tapBelow("加入語言⋯", "加入語言", "Add Language…", "Add Language")
        settings.pause(1)
        settings.shoot("languages")
        print("recorded system-screens-long-lists")
    }
}
