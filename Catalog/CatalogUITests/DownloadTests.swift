import XCTest

/// A download in Safari of iOS: the bar below the name, the × that stops it, and what is left when it has arrived or
/// has been stopped. `AttachmentRow` follows it.
///
///     Record now: system-screens-downloads on iphone
@MainActor
final class DownloadTests: XCTestCase {
    func testDownload() throws {
        let safari = try SystemApp.start("downloads", "mobilesafari", self)
        load("https://proof.ovh.net/files/10Gb.dat", safari)
        load("https://proof.ovh.net/files/1Mb.dat", safari)
        // Only a page has the menu with the downloads, the first page of Safari has none.
        load("https://example.com", safari)
        safari.tap("頁面選單", "PageFormatMenuButton", "PageMenuButton", "更多", "MoreMenuButton", isNeeded: false)
        safari.shoot("menu")
        // The menu names how many are running after the comma, so only its identifier is always the same.
        safari.tap("ShowDownloads", "下載項目", "DownloadsButton")
        safari.shoot("list")
        // The first button of a row stops the download, and starts it again afterwards.
        safari.row("10Gb")?.buttons.firstMatch.tap()
        safari.pause(1.5)
        safari.shoot("stopped")
        safari.row("10Gb")?.buttons.firstMatch.tap()
        safari.shootAtOnce("again", count: 4)
        safari.row("1Mb")?.swipeLeft()
        safari.pause(1)
        safari.shoot("swiped")
        print("recorded system-screens-downloads")
    }

    private func load(_ address: String, _ safari: SystemApp) {
        let field = safari.app.textFields.firstMatch
        guard field.waitForExistence(timeout: 10) else { return safari.shoot("without-address") }
        field.tap()
        safari.type(address + "\n")
        safari.pause(8)
        safari.shoot("asks")
        safari.tap("下載", "Download", isNeeded: false)
        safari.pause(2)
        safari.shoot("loading")
    }
}
