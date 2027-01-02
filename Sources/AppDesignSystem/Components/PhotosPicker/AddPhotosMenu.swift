import AVFoundation
import PhotosUI
import SpecRecorder
import SwiftUI
import UniformTypeIdentifiers

/// The menu of Notes to attach something, as far as it is about pictures: files, the photo library and the camera. What
/// happens to the pictures is up to the app; `AttachmentGrid` shows them. Rules: PhotosPicker.spec.md.
public struct AddPhotosMenu: View {
    private enum Problem {
        case noPermission
        /// What iOS says about a file that it cannot open.
        case unreadable(String)
        case tooMany(Int)
    }

    private let title: String
    private let remaining: Int?
    private let add: ([PickedFile]) -> Void

    @State private var showsLibrary = false
    @State private var showsCamera = false
    @State private var showsFiles = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var problem: Problem?
    @Environment(\.openURL) private var openURL

    /// The camera is offered on a device that has one, when the app says in its Info.plist what it is for
    /// (`NSCameraUsageDescription`).
    /// - Parameter remaining: How many more can be added. The button is disabled when it is 0.
    public init(_ title: LocalizedStringResource, remaining: Int? = nil, add: @escaping ([PickedFile]) -> Void) {
        self.init(String(localized: title), remaining: remaining, add: add)
    }

    @_disfavoredOverload
    public init(_ title: String, remaining: Int? = nil, add: @escaping ([PickedFile]) -> Void) {
        self.title = title
        // An app that has more than its limit already counts below 0.
        self.remaining = remaining.map { max($0, 0) }
        self.add = add
    }

    public var body: some View {
        Menu {
            Group {
                Button(word("附加檔案", in: "PhotosPicker"), systemImage: "document") { showsFiles = true }
                Divider()
                Button(word("選擇照片", in: "PhotosPicker"), systemImage: "photo.on.rectangle") { showsLibrary = true }
                if hasCamera {
                    Button(word("拍照", in: "PhotosPicker"), systemImage: "camera") { Task { await openCamera() } }
                }
            }
            .labelStyle(.automatic)
        } label: {
            Label {
                // In a list a `Button` takes the whole row, a `Menu` only its words. Where a `CommentComposer` shows
                // only the symbol there is no title, and so no room for it either.
                Text(title).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).contentShape(.rect)
                    // A menu centres the lines of its label.
                    .multilineTextAlignment(.leading)
            } icon: {
                Image(systemName: "plus")
            }
        }
        .rowTouchTarget()
        // "Attach Screenshots" in a report of TestFlight is words alone: https://apps.apple.com/tw/app/id899247664
        // Outside the label, so that a `CommentComposer` can show the plus alone.
        .labelStyle(.titleOnly)
        // iOS turns a menu round that opens upwards. The one of Notes does, and has its files at the top all the same.
        .menuOrder(.fixed)
        .disabled(remaining == 0)
        .photosPicker(
            isPresented: $showsLibrary, selection: $picked, maxSelectionCount: remaining.map { max($0, 1) },
            selectionBehavior: .ordered, matching: .images
        )
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            add(items.map { PickedFile($0) })
            picked = []
        }
        .fullScreenCover(isPresented: $showsCamera) {
            // „Some layouts can span the full display, which works well for visual, immersive interfaces":
            // https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo
            Camera { add([$0]) }.ignoresSafeArea()
        }
        .fileImporter(
            isPresented: $showsFiles, allowedContentTypes: [.image], allowsMultipleSelection: remaining != 1
        ) { result in
            switch result {
            case .success(let urls):
                guard !urls.isEmpty else { return }
                let added: ArraySlice<URL> = urls.prefix(remaining ?? urls.count)
                add(added.map { PickedFile($0) })
                if let remaining, urls.count > remaining { problem = .tooMany(remaining) }
            case .failure(let error):
                problem = .unreadable(error.localizedDescription)
            }
        }
        .alert(problemTitle, isPresented: hasProblem) {
            if case .noPermission = problem {
                Button(role: .cancel) {}
                Button(word("前往「設定」", in: "PhotosPicker")) {
                    openURL(URL(string: UIApplication.openSettingsURLString)!)
                }
            }
        } message: {
            Text(problemMessage)
        }
        .spec("AddPhotosMenu", label: title, usage: usage)
    }

    /// iOS ends an app that opens the camera without saying why.
    private var hasCamera: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
            && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    /// Without permission iOS would show a black picture and no reason.
    private func openCamera() async {
        if await AVCaptureDevice.requestAccess(for: .video) { showsCamera = true } else { problem = .noPermission }
    }

    private var hasProblem: Binding<Bool> {
        Binding { problem != nil } set: { if !$0 { problem = nil } }
    }

    private var problemTitle: String {
        switch problem {
        case .noPermission: word("無法取用相機", in: "PhotosPicker")
        case .unreadable(let reason): reason
        case .tooMany(let count): word("已加入前\(count)個", in: "PhotosPicker")
        case nil: ""
        }
    }

    private var problemMessage: String {
        switch problem {
        case .noPermission: word("你可以在「設定」中啟用相機取用權限。", in: "PhotosPicker")
        case .tooMany: word("其他的超過數量上限，沒有加入。", in: "PhotosPicker")
        case .unreadable, nil: ""
        }
    }

    private var usage: String {
        "AddPhotosMenu(\"\(title)\"\(remaining == nil ? "" : ", remaining: 5 - photos.count")) { photos += $0 }"
    }
}

/// The camera of iOS for one photo. SwiftUI has none.
private struct Camera: UIViewControllerRepresentable {
    let take: (PickedFile) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {
        context.coordinator.finish = { file in
            if let file { take(file) }
            dismiss()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var finish: (PickedFile?) -> Void = { _ in }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            finish((info[.originalImage] as? UIImage).map { PickedFile($0) })
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            finish(nil)
        }
    }
}
