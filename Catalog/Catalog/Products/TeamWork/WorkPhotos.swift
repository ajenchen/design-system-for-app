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
                store.act(on: "移除", of: [page], page: page) { _ in
                    remove()
                    log(from: photo.name, to: nil)
                }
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
                // From now on everybody sees it, unless somebody has removed it on the way.
                let pictures = page.flatMap(store.item)?.pictures ?? []
                if pictures.contains(where: { $0.id == photo.id && $0.state == .ready }) { log(from: nil, to: photo.name) }
            }
        }
    }

    /// The photos of a form came with the item, and need no words of their own.
    private func log(from before: String?, to after: String?) {
        guard let page else { return }
        let now = store.now
        store.update(page) { $0.log("照片", from: before, to: after, at: now) }
    }
}

struct WorkPicture: View {
    let photo: WorkItem.Photo

    var body: some View {
        Photo(nil, url: photo.file, aspectRatio: nil, isRounded: false)
    }
}

extension WorkItem.Photo {
    var proportions: CGFloat { url?.proportions ?? 4 / 3 }

    /// Where the picture is. The first photos are only drawn, because the examples contain none.
    @MainActor var file: URL? {
        if let url { return url }
        let file = URL.temporaryDirectory.appending(path: "\(name).png")
        if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) { return file }
        return (try? drawing.write(to: file)) == nil ? nil : file
    }

    /// The symbol in front of a hill. Like a photo it is the same in the dark.
    @MainActor private var drawing: Data {
        let size = CGSize(width: 1200, height: 900)
        let ground = hue.subtleBackground.color, drawn = hue.subtleForeground.color
        var data = Data()
        // https://developer.apple.com/documentation/uikit/uigraphicsimagerenderer
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            data = UIGraphicsImageRenderer(size: size).pngData { context in
                let all = CGRect(origin: .zero, size: size)
                // The colours let through what is below them, and a photo does not.
                UIColor.systemBackground.setFill()
                context.fill(all)
                UIColor(ground).setFill()
                context.fill(all, blendMode: .normal)
                UIColor(drawn).setFill()
                UIBezierPath(ovalIn: CGRect(x: -360, y: 585, width: 1920, height: 630)).fill(with: .normal, alpha: 0.35)
                let large = UIImage.SymbolConfiguration(pointSize: 300)
                guard let mark = UIImage(systemName: symbol, withConfiguration: large)?.withTintColor(UIColor(drawn))
                else { return }
                let scale = 360 / max(mark.size.width, mark.size.height)
                let room = CGSize(width: mark.size.width * scale, height: mark.size.height * scale)
                mark.draw(in: CGRect(
                    x: (size.width - room.width) / 2, y: (size.height - room.height) / 2, width: room.width, height: room.height
                ))
            }
        }
        return data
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
