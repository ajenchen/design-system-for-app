import Foundation

/// The made-up network of this product.
enum WorkNetwork {
    /// The recorder starts the app with this variable. It needs a few seconds for its picture of something loading.
    private static let isRecording = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"] != nil

    static func wait() async throws {
        try await Task.sleep(for: isRecording ? .seconds(8) : .seconds(1))
    }
}
