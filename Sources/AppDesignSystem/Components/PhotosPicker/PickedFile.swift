import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A picture that people chose with `AddPhotosMenu`. It is there at once, its content may still have to come from
/// iCloud.
public struct PickedFile: Identifiable, Sendable {
    public let id = UUID()
    /// That of a chosen file, with its extension. A photo is only 照片: what kind of file it is shows when it is there,
    /// `file().pathExtension`.
    public let name: String
    private let copy: @Sendable () async throws -> URL

    /// A copy in the temporary folder of the app. It fails, for example, when a photo is in iCloud and there is no
    /// network.
    public func file() async throws -> URL { try await copy() }

    init(_ item: PhotosPickerItem) {
        name = Self.photo
        copy = {
            guard let file = try await item.loadTransferable(type: PhotoFile.self) else {
                throw CocoaError(.fileReadUnknown)
            }
            return file.url
        }
    }

    init(_ url: URL) {
        name = url.lastPathComponent
        copy = {
            let mayRead = url.startAccessingSecurityScopedResource()
            defer { if mayRead { url.stopAccessingSecurityScopedResource() } }
            return try PhotoFile.copy(url)
        }
    }

    init(_ image: UIImage) {
        name = Self.photo
        copy = {
            guard let data = image.heicData() else { throw CocoaError(.fileWriteUnknown) }
            let url = try PhotoFile.folder().appending(path: Self.photo + ".heic")
            try data.write(to: url)
            return url
        }
    }

    private static var photo: String { word("照片", in: "PhotosPicker") }
}

/// iOS lends the file only for a moment, so it is copied.
private struct PhotoFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { PhotoFile(url: try copy($0.file)) }
    }

    static func copy(_ file: URL) throws -> URL {
        let copy = try folder().appending(path: file.lastPathComponent)
        try FileManager.default.copyItem(at: file, to: copy)
        return copy
    }

    /// One folder for each file, so that two with the same name do not meet.
    static func folder() throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
