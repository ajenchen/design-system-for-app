import XCTest

/// The photos of a simulator, and the page of iOS on which people choose them.
@MainActor
enum PhotoLibrary {
    /// Its library is empty until Photos has run once. The iPhone Duo of Xcode 27.1 has no Photos: it gets its photos from
    /// scripts/ios/add-photos.sh.
    static func fill() {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        // Just after its first start a simulator does not know its own apps yet, and then opening one fails the test.
        _ = home.icons.matching(NSPredicate(format: "label IN {'照片', 'Photos'}")).firstMatch
            .waitForExistence(timeout: 60)

        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        guard SystemApp.launch(photos, "com.apple.mobileslideshow") else { return }
        let welcome = photos.buttons.matching(NSPredicate(format: "label IN {'繼續', 'Continue'}")).firstMatch
        if welcome.waitForExistence(timeout: 20) { welcome.tap() }
        _ = photos.images["PXGGridLayout-Info"].firstMatch.waitForExistence(timeout: 60)

        // An app that follows another one gets a link back to it in the status bar.
        photos.terminate()
        XCUIDevice.shared.press(.home)
        _ = home.wait(for: .runningForeground, timeout: 10)
    }

    /// The photos to choose from, once they are there. iOS shows them in a process of its own, and they have a name for
    /// machines or one for people.
    static func choices(in app: XCUIApplication) -> XCUIElementQuery {
        let photos = app.images.matching(
            NSPredicate(format: "identifier == %@ OR label BEGINSWITH %@", "PXGGridLayout-Info", "照片")
        )
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 60), "The library of iOS shows no photo")
        // That process starts for the first time on this machine. It has photos early, but no answers for them.
        RunLoop.current.run(until: .now + 45)
        return photos
    }
}
