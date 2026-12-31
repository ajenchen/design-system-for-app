import AppDesignSystem
import QuickLook
import SwiftUI

/// The pictures of an item, and adding more.
struct WorkPhotos: View {
    static let limit = 5

    let photos: [WorkItem.Photo]
    /// The item on whose page this is, or `nil` in a form that is not saved yet.
    var page: WorkItem.ID?
    /// Changes the photos where they live: an item, or a form that is not saved yet.
    let update: ((inout [WorkItem.Photo]) -> Void) -> Void

    @Environment(WorkStore.self) private var store
    @State private var opened: (id: WorkItem.Photo.ID, file: URL)?

    var body: some View {
        if store.canEdit {
            Section {
                AddPhotosMenu("加入照片", remaining: Self.limit - photos.count) { files in
                    files.forEach(add)
                }
            } header: {
                Text("照片")
            } footer: {
                if photos.count >= Self.limit { Text("選取最多\(Self.limit)張照片。") }
            }
            if !photos.isEmpty {
                Section { grid }.listSectionSpacing(.photos)
            }
        } else if !photos.isEmpty {
            Section("照片") { grid }
        }
    }

    private var grid: some View {
        AttachmentGrid {
            ForEach(photos) { photo in
                AttachmentThumbnail(
                    photo.name, status: status(of: photo),
                    open: { opened = photo.file.map { (id: photo.id, file: $0) } },
                    remove: store.canEdit ? { remove(photo) } : nil
                ) {
                    WorkPicture(photo: photo).aspectRatio(photo.proportions, contentMode: .fill)
                }
                .quickLookPreview(preview(of: photo))
            }
        }
    }

    private func preview(of photo: WorkItem.Photo) -> Binding<URL?> {
        Binding { opened?.id == photo.id ? opened?.file : nil } set: { if $0 == nil { opened = nil } }
    }

    private func status(of photo: WorkItem.Photo) -> AttachmentStatus {
        switch photo.state {
        case .ready: .ready
        case .uploading: .uploading(0.6)
        case .failed: .failed(reason: "沒有網際網路連線") { send(photo, isRetry: true) }
        }
    }

    private func add(_ file: PickedFile) {
        let photo = store.photo(file)
        // What was removed before could be one too many now.
        if let page { store[undosOn: page] = [] }
        withAnimation { update { $0.append(photo) } }
        send(photo)
    }

    private func remove(_ photo: WorkItem.Photo) {
        let remove = { update { $0.removeAll { $0.id == photo.id } } }
        withAnimation {
            // Only what everybody could see already can be missed.
            if let page, photo.state == .ready {
                store.act(on: "移除", of: [page], page: page) { _ in remove() }
            } else {
                remove()
            }
        }
    }

    /// The first try fails, to show what people see then. Without its content a photo is never there.
    private func send(_ photo: WorkItem.Photo, isRetry: Bool = false) {
        update { $0.change(photo.id) { $0.state = .uploading } }
        Task {
            let url = await store.file(of: photo)
            update { $0.change(photo.id) { $0.url = url } }
            try? await WorkNetwork.wait()
            withAnimation {
                update { $0.change(photo.id) { $0.state = isRetry && url != nil ? .ready : .failed } }
            }
        }
    }
}

struct WorkPicture: View {
    let photo: WorkItem.Photo

    var body: some View {
        if let url = photo.url {
            Photo(nil, url: url, aspectRatio: nil, isRounded: false)
        } else {
            DrawnPhoto(photo.symbol, photo.hue)
        }
    }
}

extension WorkItem.Photo {
    var proportions: CGFloat { url?.proportions ?? 4 / 3 }

    /// Quick Look shows files, and the first photos are only drawn.
    @MainActor var file: URL? {
        if let url { return url }
        // https://developer.apple.com/documentation/swiftui/imagerenderer
        let drawing = ImageRenderer(content: DrawnPhoto(symbol, hue).frame(width: 1200, height: 900))
        let file = URL.temporaryDirectory.appending(path: "\(name).png")
        guard let data = drawing.uiImage?.pngData(), (try? data.write(to: file)) != nil else { return nil }
        return file
    }
}

extension URL {
    /// Width divided by height of the picture in the file.
    var proportions: CGFloat? {
        UIImage(contentsOfFile: path(percentEncoded: false)).map { $0.size.width / $0.size.height }
    }
}

extension [WorkItem.Photo] {
    mutating func change(_ id: WorkItem.Photo.ID, _ change: (inout WorkItem.Photo) -> Void) {
        for index in indices where self[index].id == id { change(&self[index]) }
    }
}
