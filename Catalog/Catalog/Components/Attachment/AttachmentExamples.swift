import AppDesignSystem
import QuickLook
import SwiftUI

enum AttachmentExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "files": AttachedFiles()
        case "photos": AttachedPhotos()
        case "uploading": UploadingAttachments()
        case "preview": AttachmentPreview()
        default: MissingExample(id: id)
        }
    }
}

/// A picture made of shapes, because the catalog contains no photos.
struct DrawnPhoto: View {
    let symbol: String
    let hue: Hue

    init(_ symbol: String, _ hue: Hue) {
        self.symbol = symbol
        self.hue = hue
    }

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            ZStack(alignment: .bottom) {
                // The colours let through what is below them, and a photo does not.
                Color(.systemBackground)
                hue.subtleBackground.color
                Ellipse()
                    .fill(hue.subtleForeground.color.opacity(0.35))
                    .frame(width: geometry.size.width * 1.6, height: side * 0.7)
                    .offset(y: side * 0.35)
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(hue.subtleForeground.color)
                    .frame(width: side * 0.4, height: side * 0.4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    /// Like a photo that comes from a file.
    var image: UIImage {
        let renderer = ImageRenderer(content: frame(width: 600, height: 450))
        renderer.scale = 2
        return renderer.uiImage ?? UIImage()
    }
}

private struct WorkshopPhoto: Identifiable {
    let id: String
    let symbol: String
    let hue: Hue
    /// Width divided by height.
    var proportions: CGFloat = 4 / 3

    static let all = [
        WorkshopPhoto(id: "木工坊的桌子", symbol: "table.furniture", hue: .orange),
        WorkshopPhoto(id: "剛鋸好的木板", symbol: "square.stack.3d.up", hue: .amber, proportions: 3 / 4),
        WorkshopPhoto(id: "量尺和鉛筆", symbol: "pencil.and.ruler", hue: .indigo, proportions: 1),
        WorkshopPhoto(id: "上漆", symbol: "paintbrush", hue: .green, proportions: 3 / 4),
        WorkshopPhoto(id: "完成的書架", symbol: "books.vertical", hue: .magenta, proportions: 3),
    ]

    @MainActor var picture: some View { DrawnPhoto(symbol, hue).aspectRatio(proportions, contentMode: .fill) }
}

/// iOS shows large what is a file.
private struct PhotoFile: Identifiable {
    let id: URL
    let size: Int64
    let picture: UIImage

    @MainActor
    init(_ photo: WorkshopPhoto) {
        picture = DrawnPhoto(photo.symbol, photo.hue).image
        let data = picture.pngData() ?? Data()
        size = Int64(data.count)
        id = URL.temporaryDirectory.appending(path: photo.id + ".png")
        try? data.write(to: id)
    }
}

private struct AttachedFiles: View {
    private struct File: Identifiable {
        let id: String
        let size: Int64
        var picture: UIImage?
    }

    @State private var own = [
        File(id: "書架草圖.png", size: 720_000, picture: DrawnPhoto("books.vertical", .magenta).image),
        File(id: "筆記.txt", size: 3_000),
    ]
    @State private var undos = Undos()

    var body: some View {
        ScrollViewReader { list in
            List {
                Section("工作坊講義") {
                    AttachmentRow("木工入門.pdf", size: 2_400_000, date: ago(minutes: 28), open: {})
                    AttachmentRow("材料清單.xlsx", size: 48_000, date: ago(days: 1), open: {})
                    AttachmentRow(
                        "第三週：量測、畫線、鋸切與安全須知（春季班最終版）.pdf", size: 8_100_000, date: ago(days: 12), open: {}
                    )
                    AttachmentRow("老師的提醒.m4a", size: 1_300_000, date: ago(days: 14), open: {})
                    AttachmentRow("上課照片.zip", size: 64_000_000, date: ago(days: 14), open: {})
                }
                if !own.isEmpty {
                    Section("我附上的") {
                        ForEach(own) { file in
                            AttachmentRow(
                                file.id, size: file.size, date: ago(minutes: 7),
                                thumbnail: file.picture.map { Image(uiImage: $0) }, open: {}
                            )
                            .contextMenu {
                                Button("移除", systemImage: "minus.circle", role: .destructive) { remove([file.id], in: list) }
                            }
                            // Calendar takes a file away from an event with this word. That of `onDelete` is 刪除.
                            .swipeActions { Button("移除", role: .destructive) { remove([file.id], in: list) } }
                        }
                        .onDelete { remove($0.map { own[$0].id }, in: list) }
                    }
                }
            }
            .undoButton($undos) { EditListButton() }
        }
    }

    /// What can be taken back is not asked about. In large text it comes back below what the screen shows.
    private func remove(_ ids: [File.ID], in list: ScrollViewProxy) {
        undos.run("移除") { $own.remove(ids)?.showing { list.scrollTo(ids[0]) } }
    }

    private func ago(days: Double = 0, minutes: Double = 0) -> Date {
        SampleData.today.addingTimeInterval(-(days * 24 * 60 + minutes) * 60)
    }
}

private struct AttachedPhotos: View {
    @State private var photos = WorkshopPhoto.all.dropLast().map { ChosenPhoto(id: $0.id, name: $0.id) }
    @State private var preview: URL?

    var body: some View {
        List {
            Section {
                AddPhotosMenu("加入照片", remaining: 5 - photos.count) { files in
                    for file in files { $photos.add(file) }
                }
            } header: {
                Text("要附上的照片")
            } footer: {
                if photos.count >= 5 { Text("選取最多5張照片。") }
            }
            if !photos.isEmpty {
                Section {
                    AttachmentGrid {
                        ForEach(photos) { photo in
                            let drawn = WorkshopPhoto.all.first { $0.id == photo.id }
                            AttachmentThumbnail(
                                photo.name, status: photo.status,
                                open: { preview = photo.url ?? drawn.map { PhotoFile($0).id } },
                                remove: { photos.removeAll { $0.id == photo.id } }
                            ) {
                                if let drawn {
                                    drawn.picture
                                } else {
                                    Photo(nil, url: photo.url, aspectRatio: photo.proportions, isRounded: false)
                                }
                            }
                        }
                    }
                }
                .listSectionSpacing(.photos)
            }
            Section("只能看的照片") {
                AttachmentGrid {
                    ForEach(WorkshopPhoto.all.suffix(2)) { photo in
                        AttachmentThumbnail(photo.id, open: { preview = PhotoFile(photo).id }) { photo.picture }
                    }
                }
            }
        }
        .quickLookPreview($preview)
    }
}

/// The most that one file may have, as the phone writes it.
private let largestFile = Int64(50_000_000).formatted(.byteCount(style: .file))

private struct UploadingAttachments: View {
    private struct File: Identifiable {
        let id: String
        var size: Int64?
        var status: AttachmentStatus
    }

    @State private var files = [
        File(id: "材料清單.xlsx", size: 48_000, status: .uploading(nil)),
        File(id: "木工入門.pdf", size: 2_700_000, status: .uploading(0.45)),
        File(id: "老師的提醒.m4a", size: 1_300_000, status: .failed(reason: "沒有網際網路連線", progress: 0.6)),
        File(id: "上課照片.zip", status: .failed(reason: "超過\(largestFile)，請換小一點的檔案")),
    ]
    @State private var photos = WorkshopPhoto.all
    @State private var isPhotoSentAgain = false
    @State private var preview: URL?

    var body: some View {
        List {
            if !files.isEmpty {
                Section("檔案") {
                    ForEach(files) { file in
                        AttachmentRow(file.id, size: file.size, status: status(of: file), stop: { remove(file) })
                            // As in `AttachedFiles`, because what has failed has no × in its row. Nobody is asked, and nothing
                            // takes it back: it was not sent yet, and what was chosen from the files is still on the phone.
                            .contextMenu {
                                Button("移除", systemImage: "minus.circle", role: .destructive) { remove(file) }
                            }
                            .swipeActions { Button("移除", role: .destructive) { remove(file) } }
                    }
                    .onDelete { files.remove(atOffsets: $0) }
                }
            }
            if !photos.isEmpty {
                Section("照片") {
                    AttachmentGrid {
                        ForEach(photos) { photo in
                            AttachmentThumbnail(
                                photo.id, status: status(of: photo), open: { preview = PhotoFile(photo).id },
                                remove: { photos.removeAll { $0.id == photo.id } }
                            ) {
                                photo.picture
                            }
                        }
                    }
                }
            }
        }
        .toolbar { EditListButton() }
        .quickLookPreview($preview)
    }

    /// What was lost on the way is sent again, and what is too large is not.
    private func status(of file: File) -> AttachmentStatus {
        guard case .failed(let reason, let progress?, _) = file.status else { return file.status }
        return .failed(reason: reason, progress: progress) {
            for index in files.indices where files[index].id == file.id { files[index].status = .uploading(progress) }
        }
    }

    private func status(of photo: WorkshopPhoto) -> AttachmentStatus {
        switch photo.id {
        case "剛鋸好的木板": .uploading(0.7)
        case "量尺和鉛筆": .uploading(nil)
        case "上漆":
            isPhotoSentAgain
                ? .uploading(0.6) : .failed(reason: "沒有網際網路連線", progress: 0.6) { isPhotoSentAgain = true }
        case "完成的書架": .failed(reason: "超過\(largestFile)，請換小一點的照片")
        default: .ready
        }
    }

    private func remove(_ file: File) { withAnimation { files.removeAll { $0.id == file.id } } }
}

private struct AttachmentPreview: View {
    @State private var files: [PhotoFile] = []
    @State private var preview: URL?

    var body: some View {
        NavigationStack {
            List(files) { file in
                AttachmentRow(
                    file.id.lastPathComponent, size: file.size, thumbnail: Image(uiImage: file.picture),
                    open: { preview = file.id }
                )
            }
            .navigationTitle("上課照片")
        }
        .quickLookPreview($preview, in: files.map(\.id))
        .onAppear {
            files = WorkshopPhoto.all.map { PhotoFile($0) }
            preview = files.first?.id
        }
    }
}
