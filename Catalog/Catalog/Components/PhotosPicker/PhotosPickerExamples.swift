import AppDesignSystem
import SwiftUI

enum PhotosPickerExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "form": DamageReport(photos: [.workshop, .studio])
        case "menu": DamageReport(photos: [])
        case "limit": DamageReport(photos: [.workshop, .studio, .stage, .lanterns, .library])
        case "message": PhotoMessage()
        default: MissingExample(id: id)
        }
    }
}

/// A photo of the form: one that was there before, or one that was just chosen.
private struct FormPhoto: Identifiable {
    let id: String
    let name: String
    var url: URL?
    var status = AttachmentStatus.ready

    var proportions: CGFloat { url?.proportions ?? 4 / 3 }
}

private struct DamageReport: View {
    private let limit = 5

    @State private var photos: [FormPhoto]
    @State private var text = "左邊的腳架鎖不緊，架上相機會慢慢往下滑。"

    init(photos: [Painting]) {
        _photos = State(initialValue: photos.map {
            FormPhoto(id: $0.id, name: $0.description, url: $0.file())
        })
    }

    var body: some View {
        Form {
            Section("哪裡壞了") {
                TextField("哪裡壞了", text: $text, axis: .vertical)
                    .accessibilityLabel("哪裡壞了")
            }
            Section {
                AddPhotosMenu("加入照片", remaining: limit - photos.count) { files in
                    for file in files { add(file) }
                }
            } footer: {
                if photos.count >= limit { Text("選取最多\(limit)張照片。") }
            }
            if !photos.isEmpty {
                Section {
                    AttachmentGrid {
                        ForEach(photos) { photo in
                            AttachmentThumbnail(
                                photo.name, status: photo.status, remove: { photos.removeAll { $0.id == photo.id } }
                            ) {
                                Photo(nil, url: photo.url, aspectRatio: photo.proportions, isRounded: false)
                            }
                        }
                    }
                }
                .listSectionSpacing(.photos)
            }
        }
    }

    private func add(_ file: PickedFile) {
        let id = file.id.uuidString
        photos.append(FormPhoto(id: id, name: file.name, status: .uploading(nil)))
        Task {
            let url = try? await file.file()
            guard let index = photos.firstIndex(where: { $0.id == id }) else { return }
            photos[index].url = url
            photos[index].status = url == nil ? .failed(reason: "無法讀取照片") : .ready
        }
    }
}

private struct PhotoMessage: View {
    private let people = SampleData.people.map(\.item)
    @State private var text = ""

    var body: some View {
        List {
            Comment("下週六還有名額嗎？", by: people[0], at: SampleData.today.addingTimeInterval(-21 * 60))
            Comment("還有三個。拍一張你的菜苗給我看看。", by: people[2], at: SampleData.today.addingTimeInterval(-13 * 60))
        }
        .columnMargins()
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text, send: { text = "" }) {
                AddPhotosMenu("加入照片") { _ in }
            }
        }
    }
}
