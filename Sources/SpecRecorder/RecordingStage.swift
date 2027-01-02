import SwiftUI

/// Put it around the first screen of an app that is recorded for Storybook:
///
///     WindowGroup { RecordingStage { _ in RootView() } }
///
/// The UI test (`ScreenRecorder`) can then start the app's first screen again, in light or dark, with the standard or a
/// larger text, from right to left or in a narrow window, without starting the app again. Without a recording, and in
/// every release build, it is just its content.
public struct RecordingStage<Content: View>: View {
    private let content: (String?) -> Content
    #if DEBUG
    @State private var remote = RecordingRemote()
    #endif

    /// - Parameter content: The app. `scene` is the scene the test asks for. It is nil when nobody records and for an app
    ///   that has only one.
    public init(@ViewBuilder content: @escaping (_ scene: String?) -> Content) {
        self.content = content
    }

    public var body: some View {
        #if DEBUG
        Group {
            if !remote.isListening {
                content(nil)
            } else if remote.turn > 0 {
                content(remote.scene).focusEffectDisabled().id(remote.turn)
            } else {
                Color(.systemBackground)
            }
        }
        .task { await remote.listen() }
        #else
        content(nil)
        #endif
    }
}

#if DEBUG
/// The test writes a line into a file: which scene, and in which settings. The app answers in the recording once the scene
/// is there.
@MainActor
@Observable
private final class RecordingRemote {
    private struct Command: Decodable {
        var turn: Int
        var scene: String?
        var isDark: Bool
        var isLargest: Bool
        /// The first of the accessibility sizes.
        var isAccessibility: Bool
        var isMirrored: Bool
        /// As one of several windows on an iPad.
        var isNarrow: Bool
    }

    private static let narrow: CGFloat = 400

    private(set) var scene: String?
    private(set) var turn = 0

    private let file = ProcessInfo.processInfo.environment["SPEC_RECORDER_COMMANDS"].map(URL.init(fileURLWithPath:))

    var isListening: Bool { file != nil }

    func listen() async {
        guard let file else { return }
        // For every element that XCTest asks about, iOS writes notes into the log and the same again here, where nobody
        // reads them. With a full page on an iPad the main thread waited for that 60 % of the time.
        dup2(open("/dev/null", O_WRONLY), STDERR_FILENO)
        HangWatch.start()
        while !Task.isCancelled {
            // Again and again, because every list is new when it appears.
            KeyboardFocus.switchOff()
            if let data = try? Data(contentsOf: file),
               let command = try? JSONDecoder().decode(Command.self, from: data), command.turn != turn {
                await show(command)
            }
            try? await Task.sleep(for: .milliseconds(80))
        }
    }

    private func show(_ command: Command) async {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        // Whatever the last scene presented has to be gone first. Otherwise it stays on top of the next one, or the next
        // one cannot present its own sheet.
        turn = 0
        for window in windows { window.keyWindow?.rootViewController?.dismiss(animated: false) }
        for _ in 0..<40 {
            try? await Task.sleep(for: .milliseconds(50))
            if windows.allSatisfy({ $0.keyWindow?.rootViewController?.presentedViewController == nil }) { break }
        }
        let style: UIUserInterfaceStyle = command.isDark ? .dark : .light
        for window in windows {
            window.traitOverrides.userInterfaceStyle = style
            window.traitOverrides.preferredContentSizeCategory =
                command.isLargest ? .accessibilityExtraExtraExtraLarge : command.isAccessibility ? .accessibilityMedium : .large
            if command.isMirrored {
                window.traitOverrides.layoutDirection = .rightToLeft
            } else {
                window.traitOverrides.remove(UITraitLayoutDirection.self)
            }
            resize(window, isNarrow: command.isNarrow || UserDefaults.standard.bool(forKey: "narrowed"))
        }
        // After a tip the windows once stayed light although their scene was dark.
        for window in windows.flatMap(\.windows) { window.overrideUserInterfaceStyle = style }
        // TRIAL: the page comes when the window has been narrow for a while, as in an app that opens in a narrow window.
        let settles = UserDefaults.standard.integer(forKey: "settles")
        if settles > 0 { try? await Task.sleep(for: .milliseconds(settles)) }
        SpecRecorder.begin(turn: command.turn)
        scene = command.scene
        turn = command.turn
    }

    /// A test cannot pull at the corner of a window, so the window in the scene becomes as wide as a narrow one is.
    private func resize(_ scene: UIWindowScene, isNarrow: Bool) {
        guard let window = scene.keyWindow else { return }
        var frame = scene.effectiveGeometry.coordinateSpace.bounds
        if isNarrow {
            frame.size.width = Self.narrow
            scene.traitOverrides.horizontalSizeClass = .compact
        } else {
            scene.traitOverrides.remove(UITraitHorizontalSizeClass.self)
        }
        if window.frame != frame { window.frame = frame }
    }
}

/// A main thread that does not answer for a minute never will, and XCTest asks for five. The longest that XCTest itself
/// kept it busy with one question was half a minute, in the rating window of iOS at the largest text. Ending the app then
/// lets the test go on, and the crash report says what the main thread was doing.
private enum HangWatch {
    @MainActor
    static func start() {
        nonisolated(unsafe) let main = pthread_self()
        Thread.detachNewThread {
            while true {
                let answer = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { answer.signal() }
                // Second by second, because the time while another app was open does not count.
                var seconds = 0
                while answer.wait(timeout: .now() + 1) == .timedOut {
                    seconds += 1
                    if seconds == 60 { pthread_kill(main, SIGABRT) }
                }
                Thread.sleep(forTimeInterval: 1)
            }
        }
    }
}

/// The simulator of an iPad behaves as if a keyboard were connected: the selected row of a list has the focus, and iOS
/// draws it blue or puts a frame around it. The pictures show an iPad without a keyboard, so lists do not take the focus
/// while somebody records.
@MainActor
private enum KeyboardFocus {
    static func switchOff() {
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] { switchOff(in: window) }
        }
    }

    private static func switchOff(in view: UIView) {
        if let list = view as? UICollectionView, list.allowsFocus { list.allowsFocus = false }
        if let table = view as? UITableView, table.allowsFocus { table.allowsFocus = false }
        if view.focusEffect != nil { view.focusEffect = nil }
        for subview in view.subviews { switchOff(in: subview) }
    }
}
#endif
