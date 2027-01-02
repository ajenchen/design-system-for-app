import Foundation
import UIKit

/// Trial: writes down what the library does to the cells of a list, and what iOS tells it about them, in the order in which
/// it happens. The names of both kinds of code are in the scene: `old` is the library as it was.
@MainActor
public enum TrialLog {
    public static var isOld = false
    private static var last: [String: String] = [:]
    private static var count = 0
    private static let start = Date()
    private static let file: URL? = {
        let environment = ProcessInfo.processInfo.environment
        return (environment["SPEC_RECORDER_OUTPUT"] ?? environment["TRIAL_OUTPUT"])
            .map { URL(fileURLWithPath: $0).deletingLastPathComponent().appending(path: "trial-log.txt") }
    }()

    public static func say(_ text: String) {
        guard let file, count < 4000 else { return }
        count += 1
        let line = Data((String(format: "%.3f ", -start.timeIntervalSinceNow) + text + "\n").utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
            try? handle.close()
        } else {
            count = 1
            try? line.write(to: file)
        }
    }

    /// Only when it is not what it was.
    static func say(_ text: String, of what: String) {
        guard last[what] != text else { return }
        last[what] = text
        say("\(what): \(text)")
    }

    static func name(_ view: UIView?) -> String {
        view.map { "\(type(of: $0)) \(String(UInt(bitPattern: ObjectIdentifier($0).hashValue) % 100_000))" } ?? "none"
    }

    static func place(_ frame: CGRect) -> String {
        String(format: "[%.1f, %.1f, %.1f, %.1f]", frame.minX, frame.minY, frame.width, frame.height)
    }

    /// All that iOS has in a cell, from the back to the front.
    static func order(in cell: UICollectionViewCell) -> String {
        cell.subviews.map { view in
            let role = view === cell.contentView ? "content" : view === cell.backgroundView ? "background"
                : view === cell.selectedBackgroundView ? "selected background" : ""
            return "\(type(of: view)) \(role) \(place(view.frame))"
        }.joined(separator: " | ")
    }
}
