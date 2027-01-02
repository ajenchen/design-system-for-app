import UIKit
import XCTest

/// Takes the picture of a screen together with everything Storybook needs to inspect it: the frames and tokens the app
/// reports about its own components, the system controls XCUITest can see, and what Apple's accessibility audit says.
///
/// The app has a `RecordingStage` around its first screen. `npm run ios:record` starts the tests and says where to write.
/// Started in another way, the tests that use this class are skipped.
@MainActor
public final class ScreenRecorder {
    /// The states of a screen that come from the settings of the phone.
    public enum Look: String, CaseIterable {
        case standard, dark, largest
    }

    /// What shows only after somebody scrolled, typed or turned the device, or in other settings than a `Look`.
    public enum State: String, CaseIterable {
        case scrolled, end, typing, searching, landscape, narrow, accessibility, mirrored
    }

    struct Problem: Error, CustomStringConvertible {
        let description: String
    }

    /// The folder with the definitions of the flows and the examples.
    public static var definitions: URL {
        get throws {
            try AppDriver.shared.definitions
        }
    }

    /// The looks in which this device shows an example. The dark changes only the colours, and those are the same on every
    /// device, so the iPhone alone shows it.
    public static var looks: [Look] {
        get throws {
            let hasDark = try AppDriver.shared.device == "iphone"
            return Look.allCases.filter { $0 != .dark || hasDark }
        }
    }

    /// Whether this run records it. Everything is recorded on the iPhone. The other devices are for screens whose layout
    /// changes with the width. A run can also be asked for a few names only.
    ///
    /// - Parameters:
    ///   - name: The name of the recording, without the device.
    ///   - group: The component or the product it belongs to. Asking for that asks for all its recordings.
    ///   - devices: The devices besides the iPhone.
    ///   - iphone: Whether the iPhone can do it.
    public static func isWanted(
        _ name: String, in group: String? = nil, devices: [String]? = nil, iphone: Bool = true
    ) throws -> Bool {
        let driver = try AppDriver.shared
        // Half open nobody records everything, so it takes whatever is asked for by name.
        if driver.device == "duo-half" { return driver.only?.contains(driver.recording(name)) == true }
        guard driver.device == "iphone" ? iphone : devices?.contains(driver.device) == true else { return false }
        guard let only = driver.only else { return true }
        return only.contains(driver.recording(name)) || group.map(only.contains) == true
    }

    public let app: XCUIApplication
    private let driver: AppDriver
    private let name: String
    private let scene: String?
    private let folder: URL
    /// A flow takes the states of its first screen before it goes on.
    private var hasStatesToTake = false
    private var edges: [[String: Any]] = []
    /// A flow in which the phone is folded or opened has pictures of two sizes.
    private var folds = false
    /// The picture that was kept last.
    private var last = Data()
    private let start = ContinuousClock.now
    private var audits = Duration.zero

    /// - Parameters:
    ///   - name: The name of the recording: `<component>-<example>` or the name of a flow file. Each device adds its own.
    ///   - scene: What the `RecordingStage` of the app gets. An app with one first screen needs none.
    public init(_ name: String, scene: String? = nil) throws {
        driver = try AppDriver.shared
        app = driver.app
        self.name = driver.recording(name)
        self.scene = scene
        folder = driver.output.appending(path: self.name)
        // plan-recordings.mjs adds the time of a test to the recording whose page it opens.
        print("opening \(self.name)")
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try restart()
        guard driver.isTurned else { return }
        try turnBack()
        try restart()
    }

    /// The recording of `<name>.flow.json`. Skips the test when this run does not record it.
    ///
    /// - Parameter product: The scene, for an app that shows more than one product.
    public static func flow(_ name: String, product: String? = nil) throws -> ScreenRecorder {
        struct Flow: Decodable {
            let devices: [String]?
            let iphone: Bool?
        }
        let file = try FileManager.default.subpathsOfDirectory(atPath: definitions.path)
            .first { ("/" + $0).hasSuffix("/\(name).flow.json") }
        guard let file else { throw Problem(description: "There is no \(name).flow.json") }
        let flow = try JSONDecoder().decode(Flow.self, from: Data(contentsOf: definitions.appending(path: file)))
        let isWanted = try Self.isWanted(name, in: product, devices: flow.devices, iphone: flow.iphone ?? true)
        try XCTSkipUnless(isWanted, "This run does not record \(name)")
        let recorder = try ScreenRecorder(name, scene: product)
        recorder.hasStatesToTake = recorder.states.isEmpty == false
        return recorder
    }

    /// Goes back to the first screen, as if the app had just been opened.
    ///
    /// - Parameter scene: Another start of the same product, for a flow that shows several, such as its error states.
    public func restart(_ look: Look = .standard, scene: String? = nil) throws {
        let scene = scene ?? self.scene
        try driver.show(scene, look: look)
        // Its symbol and its text have the name, not the view around them.
        guard !app.descendants(matching: .any).matching(identifier: "missing-example").firstMatch.exists else {
            throw Problem(description: "\(scene ?? name) does not exist")
        }
    }

    /// Does something to a control the way a person would, and remembers where that control was: the flow draws its line from there.
    ///
    /// The picture is taken once the screen stands still. A page of iOS that another process draws, such as Quick Look or
    /// the photo library, is empty and still while it loads: let `act` also wait for something that this page shows.
    public func step(from: String, to: String, on element: XCUIElement, _ act: (XCUIElement) -> Void = { $0.tap() }) throws {
        // Not where the picture shows it, so nobody could tap it there: see below.
        if !element.waitForExistence(timeout: 2) || !element.isHittable { try scrollBack(to: from) }
        guard element.waitForExistence(timeout: 10) else {
            throw Problem(description: "\(name): \(from) has no control that leads to \(to). On screen:\n\(app.debugDescription)")
        }
        edges.append(["from": from, "to": to, "frame": Self.list(place(of: element, in: from))])
        // When the app is gone, record.sh says after which of these lines.
        print("going \(name): \(from) → \(to)")
        act(element)
        try shoot(to)
    }

    // The audit after a picture tries other text sizes, and a long list can stand somewhere else when it is over: on an open
    // iPhone Duo 260 higher. `tap()` brings back what is off the screen by itself, and there that tap went nowhere, twice of
    // two times. So the list goes back first. look.mjs says when a step led to the same page again.

    /// Where a control stands in the picture of a screen, because the flow draws its line there.
    private func place(of element: XCUIElement, in id: String) -> CGRect {
        let (now, label) = (element.frame, element.label)
        return things(in: id).first { $0.label == label && $0.isLike(now) && $0.isOn(screen) }?.frame ?? now
    }

    /// Scrolls until everything stands as in the picture of a screen.
    private func scrollBack(to id: String) throws {
        let (seen, screen) = (things(in: id), screen)
        let window = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        for _ in 0..<6 {
            let moved = try Thing.all(in: describe(app.snapshot())).filter { $0.isOn(screen) }.compactMap { now in
                seen.first { $0.label == now.label && $0.isLike(now.frame) }
                    .map { (frame: now.frame, way: $0.frame.minY - now.frame.minY) }
            }
            guard let (frame, way) = moved.first(where: { abs($0.way) > 4 }) else { return }
            let part = max(-0.4 * screen.height, min(0.4 * screen.height, way))
            let start = window.withOffset(CGVector(dx: frame.midX, dy: screen.height / 2 - part / 2))
            // Without the speed that would carry it on.
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: part)), withVelocity: .slow,
                thenHoldForDuration: 0.3
            )
        }
    }

    /// Everything with a name in the picture of a screen.
    private func things(in id: String) -> [Thing] {
        let file = folder.appending(path: id + ".json")
        let screen = (try? JSONSerialization.jsonObject(with: Data(contentsOf: file))) as? [String: Any]
        return Thing.all(in: screen?["system"] as? [String: Any] ?? [:])
    }

    private struct Thing {
        let label: String
        let frame: CGRect

        /// As large, and as far from the sides.
        func isLike(_ other: CGRect) -> Bool {
            abs(frame.minX - other.minX) < 1 && abs(frame.width - other.width) < 1 && abs(frame.height - other.height) < 1
        }

        func isOn(_ screen: CGRect) -> Bool { screen.contains(CGPoint(x: frame.midX, y: frame.midY)) }

        static func all(in node: [String: Any]) -> [Thing] {
            let inside = (node["children"] as? [[String: Any]] ?? []).flatMap(all)
            guard let label = node["label"] as? String, let place = node["frame"] as? [Double], place.count == 4 else { return inside }
            return [Thing(label: label, frame: CGRect(x: place[0], y: place[1], width: place[2], height: place[3]))] + inside
        }
    }

    /// A step that no control on the screen starts, such as a message that goes away by itself.
    public func change(from: String, to: String, _ act: () throws -> Void) throws {
        // The flow draws its line from the status bar.
        edges.append(["from": from, "to": to, "frame": [0, 0, Double(screen.width), 24]])
        print("going \(name): \(from) → \(to)")
        try act()
        try shoot(to)
    }

    /// Folds an iPhone Duo or opens it, and waits until the app is on the display that people see then. The next recording
    /// begins with the phone as it was.
    ///
    /// - Parameter degrees: 0 is folded and 180 is open. What lies between them is half open.
    public func turnHinge(to degrees: Double) throws {
        folds = true
        driver.isTurned = true
        if let hinge = XCUIDevice.shared.value(forHingeKey: "hinge") {
            hinge.setValue(degrees * .pi / 180, forKey: "angle")
        } else {
            try move("\(Int(degrees))")
        }
        for _ in 0..<120 where isOnOuterDisplay != (degrees == 0) { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25)) }
        guard isOnOuterDisplay == (degrees == 0) else {
            throw Problem(description: "\(name): the app did not change the display at \(degrees) degrees")
        }
    }

    /// Leaves in a file what an iPhone Duo is to do. record.sh does it with hinge.m, and then removes the file.
    private func move(_ request: String) throws {
        let file = driver.output.deletingLastPathComponent().appending(path: "hinge-next")
        try Data(request.utf8).write(to: file, options: .atomic)
        // It sends the signal up to ten times and waits two seconds each time, on a slow machine longer.
        for _ in 0..<1200 where FileManager.default.fileExists(atPath: file.path) {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
        }
        guard !FileManager.default.fileExists(atPath: file.path) else {
            throw Problem(description: "\(name): nobody turned the phone to \(request) within five minutes")
        }
    }

    /// Turns the device until its picture is wide or high. Which way is up is not the same on the two displays of an iPhone
    /// Duo, so it tries. That one does not listen to `XCUIDevice`.
    public func turn(isWide: Bool) throws {
        driver.isTurned = true
        var seen: [String] = []
        let orientations: [(UIDeviceOrientation, String)] = [
            (.portrait, "portrait"), (.landscapeLeft, "landscape-left"), (.landscapeRight, "landscape-right"),
        ]
        for (orientation, title) in orientations {
            if driver.device.hasPrefix("duo") { try move(title) } else { XCUIDevice.shared.orientation = orientation }
            for _ in 0..<8 {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
                if (screen.width > screen.height) == isWide { return }
            }
            seen.append("\(title): \(screen.size)")
        }
        throw Problem(description: "\(name): the device does not turn, \(seen.joined(separator: ", "))")
    }

    /// As record.sh began. The test before this one can have ended anywhere.
    private func turnBack() throws {
        let hinges: [String: Double] = ["duo": 180, "duo-half": 110, "duo-folded": 0]
        let hinge = hinges[driver.device]
        if let hinge { try turnHinge(to: hinge) }
        let isWide = (hinge ?? 0) > 0
        if (screen.width > screen.height) != isWide { try turn(isWide: isWide) }
        folds = false
        driver.isTurned = false
    }

    /// The first screen after the person changed the settings of the phone: first dark mode, then light with the largest text.
    public func shootSettings(from: String) throws {
        try change(from: from, to: Look.dark.rawValue) { try restart(.dark) }
        guard try Data(contentsOf: folder.appending(path: from + ".png"))
            != Data(contentsOf: folder.appending(path: Look.dark.rawValue + ".png"))
        else { throw Problem(description: "\(name) looks the same in dark mode as in light mode") }
        try change(from: Look.dark.rawValue, to: Look.largest.rawValue) { try restart(.largest) }
    }

    /// One picture for each state that `npm run ios:states` asks of this recording. Call it while its first screen is there.
    ///
    /// - Parameters:
    ///   - text: Something longer than any field, to type.
    ///   - prepare: What leads from the start of the scene to that screen.
    public func shootStates(typing text: String = "", _ prepare: () throws -> Void = {}) {
        for state in states {
            print("going \(name): \(state.rawValue)")
            do {
                // Scrolling goes on from what is there.
                if state != .scrolled && state != .end || driver.isBusyForGood {
                    try driver.show(scene, look: .standard, state: state)
                    try prepare()
                }
                try enter(state, typing: text)
                let picture = settledPicture()
                // A page that stays as it was shows nothing new, and with a picture it would count as seen.
                if state == .scrolled || state == .end, picture == last {
                    print("\(name) has no \(state.rawValue): nothing moved")
                } else {
                    try keep(picture, as: state.rawValue, isAudited: false)
                }
            } catch {
                XCTFail("\(name), \(state.rawValue): \(error)")
            }
            leave(state)
        }
    }

    private var states: [State] {
        let wanted = driver.states[name] ?? []
        return State.allCases.filter { wanted.contains($0.rawValue) }
    }

    public func shoot(_ id: String) throws {
        try keep(settledPicture(), as: id, isAudited: true)
        guard hasStatesToTake else { return }
        hasStatesToTake = false
        shootStates()
        try restart()
    }

    private func keep(_ settled: Data, as id: String, isAudited: Bool) throws {
        var picture = settled, page = try app.snapshot(), tries = 10
        // The grey place of a photo stands still as well. One that never comes is shown as it is.
        while tries > 0, Self.isLoading(page) {
            picture = settledPicture()
            page = try app.snapshot()
            tries -= 1
        }
        let screen: [String: Any] = [
            "id": id,
            "screen": Self.list(screen),
            "own": driver.reported("nodes"),
            "rows": driver.reported("rows"),
            "system": describe(page),
            "audit": isAudited ? audit(id) : [],
        ]
        try picture.write(to: folder.appending(path: id + ".png"))
        try write(screen, to: id + ".json")
        last = picture
    }

    public func finish() throws {
        try write(["name": name, "edges": edges, "folds": folds], to: "recording.json")
        print("recorded \(name) in \(Self.seconds(.now - start)), audits \(Self.seconds(audits))")
    }

    /// What is on the display now. Two pictures in a row have to be the same. A blinking cursor never is, so give up after a
    /// while and use the last one. `XCUIApplication.screenshot()` is empty on an open iPhone Duo.
    public func settledPicture() -> Data {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4))
        let window = screen.size
        var shot = screenshot(of: window), data = shot.pngRepresentation
        for _ in 0..<12 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
            let before = data
            shot = screenshot(of: window)
            data = shot.pngRepresentation
            if data == before { break }
        }
        return upright(shot, of: window) ?? data
    }

    /// The first window, because the frame of the app itself stays upright on an open iPhone Duo.
    public var screen: CGRect { app.windows.firstMatch.frame }

    /// Only the window says on which display of an iPhone Duo the app is: since Xcode 27.3 a picture of the one that is off
    /// ends the test. The outer one is 466 by 678, and half of the inner one is another size.
    private var isOnOuterDisplay: Bool { Self.isOuterDisplay(screen.size) }

    private static func isOuterDisplay(_ window: CGSize) -> Bool { difference(window, CGSize(width: 466, height: 678)) < 2 }

    private func isOpen(_ window: CGSize) -> Bool { driver.device.hasPrefix("duo") && !Self.isOuterDisplay(window) }

    /// Of two displays, whichever way up each of them is.
    private static func difference(_ one: CGSize, _ other: CGSize) -> CGFloat {
        abs(max(one.width, one.height) - max(other.width, other.height))
            + abs(min(one.width, one.height) - min(other.width, other.height))
    }

    /// `XCUIScreen.main` is the display that is on. Before Xcode 27.3 it was always the outer one of an iPhone Duo, so there
    /// the other one is as large as the window.
    private func screenshot(of window: CGSize) -> XCUIScreenshot {
        let main = XCUIScreen.main.screenshot()
        let isOther = isOpen(window) && Self.difference(main.image.size, window) > 2
        return (isOther ? XCUIScreen.screens.last?.screenshot() : nil) ?? main
    }

    /// The picture of an open iPhone Duo is stored on its side, and so is the one of a device that somebody has turned. Of
    /// a narrow window only that window is kept. Nil when it is right as it is.
    private func upright(_ shot: XCUIScreenshot, of window: CGSize) -> Data? {
        let image = shot.image, isOnSide = isOpen(window) || window.width > window.height
        guard isOnSide || image.size.width > window.width else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        let size = CGSize(width: isOnSide ? image.size.width : window.width, height: image.size.height)
        return UIGraphicsImageRenderer(size: size, format: format).pngData { _ in image.draw(at: .zero) }
    }

    /// Audits take most of the time of a recording, so nothing is asked twice. Dark mode changes only the contrast. The
    /// other devices show the same parts in the same colours, and only their width can cut off a text or move things too
    /// close together. The pictures with the largest text say more about Dynamic Type than the audit does.
    private func audit(_ id: String) -> [[String: Any]] {
        let types: XCUIAccessibilityAuditType
        switch (Look(rawValue: id), driver.device == "iphone") {
        case (.largest, _), (.dark, false): return []
        case (.dark, true): types = .contrast
        case (_, false): types = [.hitRegion, .textClipped]
        default:
            types = [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .textClipped, .trait]
        }
        var issues: [[String: Any]] = []
        let start = ContinuousClock.now
        defer { audits += .now - start }
        do {
            try app.performAccessibilityAudit(for: types) { issue in
                // One question to the app for each problem, not one for each property.
                let element = try? issue.element?.snapshot()
                issues.append([
                    "issue": issue.compactDescription,
                    "element": element?.label ?? "",
                    "frame": element.map { Self.list($0.frame) } ?? [],
                ])
                return true
            }
        } catch {
            issues.append(["issue": "The audit did not run: \(error.localizedDescription)", "element": "", "frame": []])
            // It can leave the app as one with a keyboard does, and then it has also taken the keyboard away.
            driver.isBusyForGood = true
            print("audited \(name), \(id), and it did not end: the app starts anew before the next page")
        }
        if !driver.isBusyForGood, app.keyboards.firstMatch.exists {
            driver.isBusyForGood = true
            print("audited \(name), \(id), with a keyboard: the app starts anew before the next page")
        }
        return issues
    }

    private func write(_ value: [String: Any], to file: String) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .prettyPrinted])
        try data.write(to: folder.appending(path: file))
    }

    private static func seconds(_ duration: Duration) -> String {
        String(format: "%.1f s", duration / .seconds(1))
    }

    private static func list(_ rect: CGRect) -> [Double] {
        [rect.minX, rect.minY, rect.width, rect.height].map { (Double($0) * 1000).rounded() / 1000 }
    }

    /// As `Photo` says it to VoiceOver.
    private static func isLoading(_ element: any XCUIElementSnapshot) -> Bool {
        ["正在載入照片", "Loading photo"].contains { "\(element.label) \(element.value ?? "")".contains($0) }
            || element.children.contains(where: isLoading)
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
        // A keyboard has dozens of keys and none of them is a decision of ours.
        if element.elementType != .keyboard, !element.children.isEmpty {
            result["children"] = element.children.map(describe)
        }
        return result
    }

    private static let names: [XCUIElement.ElementType: String] = [
        .application: "Application", .window: "Window", .sheet: "Sheet", .alert: "Alert", .button: "Button",
        .navigationBar: "NavigationBar", .tabBar: "TabBar", .toolbar: "Toolbar", .keyboard: "Keyboard",
        .staticText: "Text", .image: "Image", .cell: "Cell", .collectionView: "List", .table: "List",
        .scrollView: "ScrollView", .searchField: "SearchField", .textField: "TextField", .secureTextField: "SecureField",
        .textView: "TextEditor", .switch: "Toggle", .toggle: "Toggle", .slider: "Slider", .stepper: "Stepper",
        .datePicker: "DatePicker", .picker: "Picker", .pickerWheel: "Picker", .segmentedControl: "SegmentedControl",
        .menu: "Menu", .menuItem: "MenuItem", .popover: "Popover", .progressIndicator: "ProgressView",
        .activityIndicator: "ProgressView", .link: "Link", .pageIndicator: "PageControl",
    ]
}

/// Starts the app once and tells it what to show (`RecordingStage` in the app).
@MainActor
final class AppDriver {
    /// Only `npm run ios:record` says what to record and where to write.
    static var shared: AppDriver {
        get throws {
            guard let started else { throw XCTSkip("Start it with npm run ios:record") }
            return started
        }
    }
    private static let started = AppDriver()

    let app = XCUIApplication()
    let output: URL
    let definitions: URL
    /// `iphone`, `ipad`, `duo`, `duo-half` or `duo-folded`.
    let device: String
    /// The names of recordings, components and products to record. Nil means everything.
    let only: Set<String>?
    /// The states that each recording has to show, by its name.
    let states: [String: [String]]
    private let live: URL
    private let command: URL
    private var turn = 0
    /// XCTest sometimes sees no end of the animations any more, in the apps of iOS as well, and waits a minute before and
    /// after each tap, on all pages that come later. Only a new start ends that. It often begins with the audit of a page
    /// with an open keyboard, or with one that does not end.
    var isBusyForGood = false
    /// When the last page was asked for. After two minutes XCTest has waited since then: a slow Mac alone took 68 seconds
    /// from one page to the next.
    private var asked = Date()
    /// Somebody folded or turned the device in this run.
    var isTurned = false
    /// How many screens in a row the app crashed on.
    private var crashes = 0

    private init?() {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["RECORDING_DIR"], let definitions = environment["RECORDING_DEFINITIONS"] else {
            return nil
        }
        self.definitions = URL(fileURLWithPath: definitions)
        output = URL(fileURLWithPath: path)
        device = environment["RECORDING_DEVICE"] ?? "iphone"
        only = environment["RECORDING_ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
        states = environment["RECORDING_STATES"].flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0)) }
            .flatMap { try? JSONDecoder().decode([String: [String]].self, from: $0) } ?? [:]
        // Each machine writes its own files, also when two simulators share a disk.
        let own = ProcessInfo.processInfo.globallyUniqueString
        live = FileManager.default.temporaryDirectory.appending(path: own + ".live.json")
        command = FileManager.default.temporaryDirectory.appending(path: own + ".command.json")
        let language = (environment["RECORDING_LANGUAGE"] ?? "zh-Hant-TW").split(separator: "-")
        app.launchArguments = [
            "-AppleLanguages", "(\(language.dropLast().joined(separator: "-")))",
            "-AppleLocale", "\(language[0])_\(language[language.count - 1])",
        ]
        app.launchEnvironment = ["SPEC_RECORDER_OUTPUT": live.path, "SPEC_RECORDER_COMMANDS": command.path]
    }

    func recording(_ name: String) -> String {
        device == "iphone" ? name : "\(name)-\(device)"
    }

    func show(_ scene: String?, look: ScreenRecorder.Look, state: ScreenRecorder.State? = nil) throws {
        guard crashes < 2 else {
            throw ScreenRecorder.Problem(description: "Not recorded: the app crashed on two screens in a row before this one")
        }
        turn += 1
        var line: [String: Any] = [
            "turn": turn, "isDark": look == .dark, "isLargest": look == .largest, "isAccessibility": state == .accessibility,
            "isMirrored": state == .mirrored, "isNarrow": state == .narrow,
        ]
        line["scene"] = scene
        try JSONSerialization.data(withJSONObject: line).write(to: command, options: .atomic)
        if isBusyForGood || asked.timeIntervalSinceNow < -120 {
            app.terminate()
            isBusyForGood = false
        }
        asked = Date()
        if app.state != .runningForeground {
            // An app that opens while another one is in front gets a link back to it below the clock.
            XCUIDevice.shared.press(.home)
            app.launch()
        }
        if !answers() {
            // Something the app presented may block it. Starting again always works, unless the app crashes.
            app.terminate()
            app.launch()
            if !answers(), app.state == .notRunning {
                crashes += 1
                throw ScreenRecorder.Problem(description: "The app crashed instead of showing \(scene ?? "its first screen")")
            }
        }
        crashes = 0
        XCTAssertEqual(report()?["turn"] as? Int, turn, "The app did not show \(scene ?? "its first screen"). Is there a RecordingStage?")
    }

    /// Waits until the app shows what it was asked for. Nobody waits for an app that is gone.
    private func answers() -> Bool {
        for _ in 0..<200 {
            if report()?["turn"] as? Int == turn { return true }
            if app.state == .notRunning { return false }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return false
    }

    func reported(_ what: String) -> [Any] {
        report()?[what] as? [Any] ?? []
    }

    private func report() -> [String: Any]? {
        (try? Data(contentsOf: live)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
    }
}

private extension XCUIDevice {
    /// `XCUIDevice.hinge` is in Apple's documentation, but the Xcode of the hosted Macs does not know it yet. Asked by
    /// its name, it is there as soon as they have a newer one, and until then nothing breaks.
    func value(forHingeKey key: String) -> NSObject? {
        responds(to: Selector(key)) ? value(forKey: key) as? NSObject : nil
    }
}
