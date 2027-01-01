import SpecRecorder
import SwiftUI

/// One attached file as a row in a `List`: its kind, its name, its date and size, or how the upload is going.
/// Rules: Attachment.spec.md.
public struct AttachmentRow: View {
    private let name: String
    private let size: Int64?
    private let date: Date?
    private let thumbnail: Image?
    private let status: AttachmentStatus
    private let open: (() -> Void)?
    private let stop: (() -> Void)?

    /// The list of Files: every picture has the same square, `file-column`.
    @ScaledMetric(relativeTo: .body) private var column: CGFloat = 48
    /// `file-name-start`
    private let pictureToName: CGFloat = 12
    private let radius: CGFloat = 3

    @Environment(\.today) private var today
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - name: With its extension, which also decides about the icon.
    ///   - size: In bytes. While the file uploads, the row says how much of it has arrived.
    ///   - date: When it was changed or added, before the size as in Files.
    ///   - thumbnail: Instead of the icon that iOS has for this kind of file.
    ///   - open: Shows the file, usually with `quickLookPreview`, as soon as it has arrived.
    ///   - stop: Stops the upload. A file that has arrived is taken away as in every list: `ForEach { … }.onDelete`.
    public init(
        _ name: String,
        size: Int64? = nil,
        date: Date? = nil,
        thumbnail: Image? = nil,
        status: AttachmentStatus = .ready,
        open: (() -> Void)? = nil,
        stop: (() -> Void)? = nil
    ) {
        self.name = name
        self.size = size
        self.date = date
        self.thumbnail = thumbnail
        self.status = status
        self.open = open
        self.stop = stop
    }

    public var body: some View {
        Group {
            if case .ready = status, let open {
                // The only button of the row, so the whole row reacts to the finger like every other row.
                Button(action: open) { row }.foregroundStyle(.primary)
            } else {
                row
            }
        }
        .announcesFailure(status.failure.map { word("\(name)，\($0)", in: "Attachment") })
        .spec(
            "AttachmentRow",
            label: name,
            usage: "AttachmentRow(file.name, size: file.size, date: file.date, open: { preview = file.url })"
        )
    }

    private var row: some View {
        RowStack {
            picture.rowPart(.picture)
            if let progress = status.progress {
                // iOS puts them as far apart as Safari: `transfer-amount-gap`, `transfer-bar-place`.
                ProgressView(value: progress) { title } currentValueLabel: { belowBar(progress) }
                    // Grey as soon as it has stopped, as in Safari: `downloads-stopped`.
                    .tint(status.isUploading ? Color.accentColor : Color(.systemGray))
                    .rowPart(.content)
            } else {
                title
                    .accessibilityLabel(note.isEmpty ? name : "\(name)，\(note)")
                    .rowPart(.name)
                if !note.isEmpty {
                    details
                        .accessibilityHidden(true)
                        .padding(.top, nameToNote - RowMetrics.titleToNote)
                        .rowPart(.note)
                }
            }
            button
        }
        .contentShape(.rect)
    }

    private var title: some View {
        Text(name).spec("Text", label: name, tokens: [.font(.body), .foreground("Color(.label)", Color(.label))])
    }

    @ViewBuilder
    private var button: some View {
        switch status {
        case .uploading:
            if let stop {
                atEnd(
                    // As large as in Safari: `transfer-cancel-width`.
                    Button(action: stop) { Image(systemName: "xmark").font(.subheadline).imageScale(.large) }
                        .accessibilityLabel(word("取消上傳\(name)", in: "Attachment"))
                )
            }
        case .failed(_, _, let retry?): atEnd(SendAgainButton(name: name, send: retry))
        case .failed, .ready: EmptyView()
        }
    }

    /// Together with the distance that iOS leaves by itself, the 24 of Safari: `transfer-bar-end`.
    private let roomBeforeButton: CGFloat = 16

    /// The largest text has it below, where it begins at the edge.
    private func atEnd(_ button: some View) -> some View {
        button
            .touchTarget()
            .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 0 : roomBeforeButton)
            .rowPart(.control)
    }

    /// Files leaves 2.67 and Safari 4: `file-note-gap`, `transfer-note-gap`.
    private var nameToNote: CGFloat { isInTransfer ? 4 : 2.67 }

    /// Safari writes smaller than Files: `file-note-height`, `transfer-amount-height`.
    private var noteStyle: Font.TextStyle { isInTransfer ? .caption : .footnote }

    private var isInTransfer: Bool {
        if case .ready = status { false } else { true }
    }

    /// Why it has stopped, or else how much has arrived.
    @ViewBuilder
    private func belowBar(_ progress: Double) -> some View {
        if case .failed(let reason?, _, _) = status {
            words(reason, isFailure: true)
        } else if let size {
            words(arrived(Int64(Double(size) * progress), of: size))
        }
    }

    /// In the middle of its column and in its own proportions, so that all names start at the same place.
    @ViewBuilder
    private var picture: some View {
        if let image = thumbnail ?? icon {
            image
                .resizable()
                .scaledToFit()
                .accessibilityIgnoresInvertColors(thumbnail != nil)
                // The paper of an icon has its own corners.
                .clipShape(.rect(cornerRadius: thumbnail == nil ? 0 : radius, style: .continuous))
                .frame(width: column, height: column)
                .padding(.trailing, pictureToName - RowMetrics.pictureToText)
                .accessibilityHidden(true)
        }
    }

    /// An icon of iOS is 51 and empty at the edge. Safari puts it into its square of 48 as it is, so the paper is not
    /// smaller: `transfer-paper-height`.
    private var icon: Image? {
        let icon = UIDocumentInteractionController(url: URL(filePath: "/\(name)")).icons.last
        guard let picture = icon?.cgImage else { return nil }
        let side = CGFloat(picture.width) * 48 / 51
        let start = ((CGFloat(picture.width) - side) / 2).rounded(.down)
        let square = CGRect(x: start, y: start, width: side, height: side)
        return picture.cropping(to: square).map { Image(uiImage: UIImage(cgImage: $0)) }
    }

    private var note: String {
        switch status {
        case .ready: dateAndSize
        case .uploading: word("等待中⋯", in: "Attachment")
        case .failed: status.failure ?? ""
        }
    }

    /// 「上午9:32 - 2.4 MB」, 「昨天 - 2.4 MB」, 「2018/9/10 - 2.4 MB」, as in Files.
    private var dateAndSize: String {
        let bytes = size.map(amount)
        let day = date.map { date in
            Calendar.current.isDate(date, inSameDayAs: today)
                ? date.formatted(date: .omitted, time: .shortened)
                : date.dayText(.numeric, today: today)
        }
        guard let day, let bytes else { return day ?? bytes ?? "" }
        return word("\(day) - \(bytes)", in: "Attachment")
    }

    private func arrived(_ part: Int64, of all: Int64) -> String {
        word("\(amount(part))/\(amount(all))", in: "Attachment")
    }

    private func amount(_ bytes: Int64) -> String { bytes.formatted(.byteCount(style: .file)) }

    private var details: some View { words(note, isFailure: status.failure != nil) }

    private func words(_ words: String, isFailure: Bool = false) -> some View {
        Text(words)
            .font(.system(noteStyle))
            .foregroundStyle(isFailure ? RowStyle(ColorToken.errorText.color) : .value)
            .spec(
                "Text",
                label: words,
                tokens: [
                    .font(noteStyle),
                    isFailure
                        ? .foreground(NamedColor(.errorText))
                        : .foreground("Color(.secondaryLabel)", Color(.secondaryLabel)),
                ]
            )
    }
}
