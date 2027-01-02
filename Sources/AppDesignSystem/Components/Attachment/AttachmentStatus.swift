import SwiftUI

/// How far an attachment is on its way.
public enum AttachmentStatus {
    case ready
    /// From 0 to 1. `nil` while it waits for its turn.
    case uploading(Double?)
    /// - Parameters:
    ///   - progress: How much had arrived, from 0 to 1. Leave it out when trying again starts from the beginning.
    ///   - retry: Leave it out when trying again cannot help, for example because the file is too large.
    case failed(reason: String? = nil, progress: Double? = nil, retry: (@MainActor () async -> Void)? = nil)

    /// Why it did not work, or `nil` when it did not fail.
    var failure: String? {
        guard case .failed(let reason, _, _) = self else { return nil }
        return reason ?? word("無法上傳", in: "Attachment")
    }

    /// How much has arrived, or had arrived when it stopped, from 0 to 1. 0 of 0 bytes is no number, and counts as 0.
    var progress: Double? {
        let given: Double? = switch self {
        case .ready: nil
        case .uploading(let progress), .failed(_, let progress, _): progress
        }
        return given.map { $0.isFinite ? min(max($0, 0), 1) : 0 }
    }

    var isUploading: Bool {
        if case .uploading = self { true } else { false }
    }
}

/// Sends again what did not arrive, with one tap, as in the downloads of Safari. At the end of a row, and on a photo.
struct SendAgainButton: View {
    let name: String
    let send: @MainActor () async -> Void
    /// On a photo: all of it answers.
    var fillsItsPlace = false

    @State private var isWorking = false

    var body: some View {
        if isWorking {
            filling(ProgressView())
                .accessibilityLabel(word("\(name)，\(word("重試中⋯"))", in: "Attachment"))
        } else {
            Button {
                isWorking = true
                Task {
                    await send()
                    isWorking = false
                }
            } label: {
                // As large as in Safari: `transfer-again-width`.
                filling(Image(systemName: "arrow.clockwise").font(.subheadline).imageScale(.large))
            }
            .accessibilityLabel(word("\(name)，\(word("再試一次"))", in: "Attachment"))
        }
    }

    private func filling(_ content: some View) -> some View {
        content
            .frame(maxWidth: fillsItsPlace ? .infinity : nil, maxHeight: fillsItsPlace ? .infinity : nil)
            .contentShape(.rect)
    }
}

/// The × on a photo: takes it away again, or stops its upload.
struct RemovePhotoButton: View {
    let name: String
    let isUploading: Bool
    /// Half outside of the photo, with a ring in the colour of a page, as in a report of TestFlight. Otherwise inside, as in Messages.
    let isOnCorner: Bool
    let action: () -> Void

    /// 2 more than the disc on every side: https://apps.apple.com/tw/app/id899247664
    private static var ring: CGFloat { 22 }

    var body: some View {
        Button(action: action) {
            // The place that a finger needs lies in the corner, and the × in its middle. Its disc is 18 wide in
            // Messages, `photo-messages-field`, and in TestFlight.
            // The colours are said here, because inside of a button everything else takes the accent colour.
            Image(systemName: "xmark.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color(isOnCorner ? UIColor.systemGray : .darkGray))
                .font(.system(size: 18))
                .background {
                    if isOnCorner {
                        Circle().fill(Color(.systemBackground)).frame(width: Self.ring, height: Self.ring)
                    }
                }
                .inTouchTarget()
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        // It covers no more of the photo with larger text. Who needs it larger presses it for a moment.
        .dynamicTypeSize(.large)
        .accessibilityShowsLargeContentViewer { Label(label, systemImage: "xmark.circle.fill") }
    }

    private var label: String {
        isUploading ? word("取消上傳\(name)", in: "Attachment") : word("移除\(name)")
    }
}
