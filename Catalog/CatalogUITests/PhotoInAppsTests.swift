import SpecRecorderTesting
import XCTest

/// A photo in the field of Messages, also with larger text, which `AttachmentThumbnail` follows. And in Photos the names
/// on its albums, an opened album and an opened photo, for a grid of things that people find by their picture.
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
        for look in ["standard", "largest"] {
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
        photos.tapBelow("相簿", "Albums")
        photos.pause(3)
        photos.shoot("albums")
        photos.row("春天的步道")?.tap()
        photos.pause(3)
        photos.shoot("album")
        PhotoLibrary.choices(in: photos.app).firstMatch.tap()
        photos.pause(3)
        photos.shoot("photo")
        print("recorded system-screens-photos-collections")
    }

    /// Trial: the albums of Photos and our grid on an iPhone Duo that is held upright, and both with Increase Contrast.
    func testTrial() throws {
        let photos = try SystemApp.start("trial", "mobileslideshow", self)
        try XCTSkipUnless(photos.device == "duo", "Only an open iPhone Duo")
        PhotoLibrary.fill()
        openCollections(photos)
        for album in ["春天的步道", "攝影棚開放日"] { makeAlbum(album, in: photos) }
        // Its name has no photo to stand on.
        makeAlbum("週末市集", in: photos, isEmpty: true)
        func openAlbums() {
            openCollections(photos)
            photos.tapBelow("相簿", "Albums")
            photos.pause(3)
        }
        openAlbums()
        photos.shoot("albums")
        turn(photos, isWide: false)
        photos.shoot("albums-upright")
        // Photos starts again, because it may read the setting only then.
        ask("contrast-enabled", photos)
        openAlbums()
        photos.shoot("albums-upright-contrast")
        turn(photos, isWide: true)
        photos.shoot("albums-contrast")
        let contacts = try SystemApp("trial", "com.apple.MobileAddressBook")
        contacts.open()
        contacts.shoot("contacts-contrast")

        let grid = try ScreenRecorder("trial-photo-grid", scene: "Photo/grid")
        try grid.shoot("contrast")
        try grid.turn(isWide: false)
        try grid.shoot("upright-contrast")
        ask("contrast-disabled", photos)
        try grid.restart()
        try grid.shoot("upright")
        try grid.turn(isWide: true)
        try grid.shoot("wide")
        try grid.finish()
    }

    private func turn(_ photos: SystemApp, isWide: Bool) {
        for way in ["portrait", "landscape-left", "landscape-right"] {
            ask(way, photos)
            let window = photos.app.window.frame
            if (window.width > window.height) == isWide { return }
        }
        XCTFail("The phone does not turn")
    }

    /// record.sh does what the file says, and then removes it.
    private func ask(_ request: String, _ photos: SystemApp) {
        let recordings = URL(filePath: ProcessInfo.processInfo.environment["RECORDING_DIR"] ?? "")
        let file = recordings.deletingLastPathComponent().appending(path: "hinge-next")
        do { try Data(request.utf8).write(to: file, options: .atomic) } catch { XCTFail("\(request): \(error)") }
        for _ in 0..<1200 where FileManager.default.fileExists(atPath: file.path) { photos.pause(0.25) }
        photos.pause(4)
    }

    /// The page with what is new in Photos comes a moment after the first tap.
    private func openCollections(_ photos: SystemApp) {
        photos.open()
        photos.tap("CollectionsTab", "選集", "Collections")
        guard photos.app.buttons["繼續"].firstMatch.waitForExistence(timeout: 10) else { return }
        photos.tap("繼續")
    }

    /// From the button of the shelf without albums, or from the page of all albums.
    private func makeAlbum(_ name: String, in photos: SystemApp, isEmpty: Bool = false) {
        if !photos.tap("製作", "Create", isNeeded: false) {
            photos.tapBelow("相簿", "Albums")
            photos.pause(2)
            photos.shoot("albums-before")
            photos.tap("加入", "新增", "製作", "Create", "新增相簿或檔案夾", "plus")
        }
        photos.shoot("album-menu")
        photos.tap("新增相簿", "新相簿", "New Album", isNeeded: false)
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
