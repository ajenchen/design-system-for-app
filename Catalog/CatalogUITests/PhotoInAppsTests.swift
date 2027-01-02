import SpecRecorderTesting
import XCTest

/// A photo in the field of Messages, also with larger text, which `AttachmentThumbnail` follows. And in Photos the names
/// on its albums, an opened album and an opened photo, for a grid of things that people find by their picture. On an iPhone
/// Duo also the albums while it is held upright, and with Increase Contrast.
///
///     Record now: system-screens-photo-messages on iphone ipad
///     Record now: system-screens-photos-collections on iphone ipad duo
@MainActor
final class PhotoInAppsTests: XCTestCase {
    func testMessages() throws {
        let messages = try SystemApp.start("photo-messages", "MobileSMS", self)
        PhotoLibrary.fill()
        messages.open()
        attachPhoto(messages)
        messages.shoot("chosen")
        messages.write("這把梯子", in: "messageBodyField", "訊息", "iMessage")
        messages.shoot("field")
        messages.tap("傳送", "sendButton", "Send")
        messages.pause(3)
        messages.shoot("sent")
        // Photos and words scroll as one.
        attachPhoto(messages)
        messages.write("這把梯子", in: "messageBodyField", "訊息", "iMessage")
        messages.type(String(repeating: "\n梯子放在門口", count: 16))
        messages.shoot("field-lines")
        XCUIDevice.shared.orientation = .landscapeLeft
        messages.pause(3)
        messages.shoot("field-turned")
        XCUIDevice.shared.orientation = .portrait
        messages.pause(2)
        // Does a photo in the field grow with the text?
        messages.open(largest: true)
        attachPhoto(messages)
        messages.shoot("field-largest")
        print("recorded system-screens-photo-messages")
    }

    func testCollections() throws {
        let photos = try SystemApp.start("photos-collections", "mobileslideshow", self)
        PhotoLibrary.fill()
        photos.open()
        // Trial: of an iPad only the albums are measured.
        for look in ["standard", "largest"] where look == "standard" || photos.device != "ipad" {
            if look == "largest" { photos.open(largest: true) }
            photos.tap("CollectionsTab", "選集", "Collections")
            photos.pause(3)
            photos.shoot(look)
            photos.app.window.swipeUp(velocity: .slow)
            photos.pause(1)
            photos.shoot("\(look)-scrolled")
        }
        openCollections(photos)
        for album in ["春天的步道", "攝影棚開放日"] { makeAlbum(album, in: photos) }
        // Its name has no photo to stand on.
        makeAlbum("週末市集", in: photos, isEmpty: true)
        openAlbums(photos)
        photos.shoot("albums")
        if photos.device == "duo" { shootAlbumsOnDuo(photos) }
        if photos.device == "ipad" { return print("recorded system-screens-photos-collections") }
        photos.row("春天的步道")?.tap()
        photos.pause(3)
        photos.shoot("album")
        PhotoLibrary.choices(in: photos.app).firstMatch.tap()
        photos.pause(3)
        photos.shoot("photo")
        print("recorded system-screens-photos-collections")
    }

    /// The page with what is new in Photos comes a moment after the first tap.
    private func openCollections(_ photos: SystemApp) {
        photos.open()
        photos.tap("CollectionsTab", "選集", "Collections")
        guard photos.app.buttons["繼續"].firstMatch.waitForExistence(timeout: 10) else { return }
        photos.tap("繼續")
    }

    private func openAlbums(_ photos: SystemApp) {
        photos.tapBelow("相簿", "Albums")
        photos.pause(3)
    }

    /// Photos lies on its side again whenever it opens, so the upright picture comes before it has to open again. That it does
    /// for the contrast, because it may read the setting only then.
    private func shootAlbumsOnDuo(_ photos: SystemApp) {
        if turn(photos, isWide: false) { photos.shoot("albums-upright") }
        turn(photos, isWide: true)
        addTeardownBlock { @MainActor in self.ask("disabled", in: "contrast-next", photos, within: 30) }
        if ask("enabled", in: "contrast-next", photos, within: 30) {
            openCollections(photos)
            openAlbums(photos)
            if turn(photos, isWide: true) { photos.shoot("albums-contrast") }
            ask("disabled", in: "contrast-next", photos, within: 30)
        }
        openCollections(photos)
        openAlbums(photos)
    }

    /// Which way is up is not the same on the two displays of an iPhone Duo, so it tries, as `ScreenRecorder` does.
    @discardableResult
    private func turn(_ photos: SystemApp, isWide: Bool) -> Bool {
        func isTurned() -> Bool {
            let window = photos.app.window.frame
            return (window.width > window.height) == isWide
        }
        for way in ["portrait", "landscape-left", "landscape-right"] where !isTurned() {
            ask(way, in: "hinge-next", photos, within: 300)
            for _ in 0..<8 where !isTurned() { photos.pause(0.5) }
        }
        // What moves when it turns has come to rest.
        photos.pause(2)
        return isTurned()
    }

    /// The Mac does what the file says, and then removes it: record.sh turns the phone, and ios-now.yml sets Increase Contrast.
    /// - Returns: Whether it was done in so many seconds.
    @discardableResult
    private func ask(_ request: String, in name: String, _ photos: SystemApp, within seconds: Double) -> Bool {
        let recordings = URL(filePath: ProcessInfo.processInfo.environment["RECORDING_DIR"] ?? "")
        let file = recordings.deletingLastPathComponent().appending(path: name)
        let isThere = { FileManager.default.fileExists(atPath: file.path) }
        guard (try? Data(request.utf8).write(to: file, options: .atomic)) != nil else { return false }
        for _ in 0..<Int(seconds * 4) where isThere() { photos.pause(0.25) }
        guard isThere() else { return true }
        print("SYSTEM photos-collections: nobody did \(request) in \(name)")
        try? FileManager.default.removeItem(at: file)
        return false
    }

    /// From the button of the shelf without albums, or from the page of all albums.
    private func makeAlbum(_ name: String, in photos: SystemApp, isEmpty: Bool = false) {
        let isFirst = photos.tap("製作", "Create", isNeeded: false)
        if !isFirst {
            photos.tapBelow("相簿", "Albums")
            photos.pause(2)
            photos.shoot("albums-before")
            // Its button for more albums is called 加號 on an iPhone Duo.
            photos.tap("AlbumsBarCreateMenu", "加號", "加入", "新增", "製作", "Create", "新增相簿或檔案夾", "plus")
        }
        photos.shoot("album-menu")
        if !photos.tap("新增相簿", "新相簿", "New Album", isNeeded: false), !isFirst {
            let buttons = photos.app.buttons
            print("SYSTEM photos-collections: no 新增相簿 in \(buttons.allElementsBoundByIndex.map(\.label))")
            let other = NSPredicate(format: "label CONTAINS '相簿' AND NOT (label CONTAINS '檔案夾' OR label CONTAINS '共享')")
            buttons.matching(other).allElementsBoundByIndex.first { $0.isHittable }?.tap()
            photos.pause(1.5)
        }
        photos.shoot("album-new")
        let fields = [photos.app.textFields.firstMatch, photos.app.textViews.firstMatch]
        if let field = fields.first(where: \.exists) { field.tap() }
        photos.type(name)
        photos.shoot("album-named")
        if !isEmpty {
            photos.tap("加入照片", "新增照片", "Add Photos")
            let choices = PhotoLibrary.choices(in: photos.app).allElementsBoundByIndex.filter(\.isHittable)
            choices.prefix(5).forEach { $0.tap() }
            photos.shoot("album-photos")
            photos.tap("加入", "完成", "Add", "Done")
        }
        photos.shoot("album-made")
        photos.tap("完成", "儲存", "製作", "Done", "Save", "Create", isNeeded: false)
        photos.pause(2)
        photos.shoot("album-saved")
        openCollections(photos)
    }

    private func attachPhoto(_ messages: SystemApp) {
        messages.toFirstPage()
        messages.app.cells.firstMatch.tap()
        messages.pause(2)
        messages.tap("加號", "entryViewPlusButton", "Add")
        messages.tap("照片", "Photos")
        choose(messages)
    }

    private func choose(_ system: SystemApp) {
        let photo = PhotoLibrary.choices(in: system.app).firstMatch
        guard photo.exists else { return system.shoot("without-photos") }
        photo.tap()
        system.pause(2)
        system.tap("加入", "完成", "Add", "Done", isNeeded: false)
        system.pause(3)
    }
}
