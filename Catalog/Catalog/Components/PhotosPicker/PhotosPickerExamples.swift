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

/// A photo of a page: one that was there before, or one that was just chosen.
struct ChosenPhoto: Identifiable {
    let id: String
    let name: String
    var url: URL?
    var status = AttachmentStatus.ready

    /// Width divided by height.
    var proportions: CGFloat {
        let picture = url.flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
        return picture.map { $0.size.width / $0.size.height } ?? 4 / 3
    }
}

@MainActor
extension Binding<[ChosenPhoto]> {
    /// It is on the page at once, and its content may still have to come from iCloud.
    func add(_ file: PickedFile) {
        let name = file.numbered(beside: wrappedValue.map(\.name))
        wrappedValue.append(ChosenPhoto(id: file.id.uuidString, name: name))
        Task { await read(file) }
    }

    private func read(_ file: PickedFile) async {
        change(file) { $0.status = .uploading(nil) }
        let url = try? await file.file()
        change(file) {
            $0.url = url
            $0.status = url == nil ? .failed(reason: "無法讀取照片", retry: { await read(file) }) : .ready
        }
    }

    private func change(_ file: PickedFile, _ change: (inout ChosenPhoto) -> Void) {
        guard let index = wrappedValue.firstIndex(where: { $0.id == file.id.uuidString }) else { return }
        change(&wrappedValue[index])
    }
}

private extension PickedFile {
    /// Every photo of the library and of the camera is called 「照片」. With a number everybody knows which one an ×
    /// takes away. The name of a chosen file, with its extension, stays as it is.
    func numbered(beside others: [String]) -> String {
        if name.contains(".") { return name }
        let number = (1...).first { !others.contains("\(name)\($0)") } ?? 1
        return "\(name)\(number)"
    }
}

private struct DamageReport: View {
    private let limit = 5

    @State private var photos: [ChosenPhoto]
    @State private var text = "左邊的腳管鎖不緊，架上相機會慢慢往下滑。"

    init(photos: [Painting]) {
        _photos = State(initialValue: photos.map {
            ChosenPhoto(id: $0.id, name: $0.description, url: $0.file())
        })
    }

    var body: some View {
        Form {
            Section("哪裡壞了") {
                TextField("哪裡壞了", text: $text, axis: .vertical)
                    .accessibilityLabel("哪裡壞了")
                    .staysInSight()
            }
            Section {
                AddPhotosMenu("加入照片", remaining: limit - photos.count) { files in
                    for file in files { $photos.add(file) }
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
}

private struct PhotoMessage: View {
    private struct Sent: Identifiable {
        let id = UUID()
        let text: String
        let photos: Set<ChosenPhoto.ID>
    }

    private let people = SampleData.people.map(\.item)
    @State private var text = ""
    /// Those in the field and those that were sent. One that is still on its way then, or has failed, arrives in the comment.
    @State private var photos: [ChosenPhoto] = []
    @State private var sent: [Sent] = []

    var body: some View {
        List {
            Comment("下週六還有名額嗎？", by: people[0], at: SampleData.today.addingTimeInterval(-21 * 60))
            Comment("還有三個。拍一張你的菜苗給我看看。", by: people[2], at: SampleData.today.addingTimeInterval(-13 * 60))
            ForEach(sent) { message in
                Comment(message.text, by: people[0], at: SampleData.today, attachments: {
                    if !message.photos.isEmpty {
                        AttachmentGrid {
                            ForEach(photos.filter { message.photos.contains($0.id) }) { photo in
                                AttachmentThumbnail(photo.name, status: photo.status) { picture(of: photo) }
                            }
                        }
                    }
                })
            }
        }
        .columnMargins()
        .safeAreaPadding(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .modifier(GoesToNewest(newest: sent.last?.id))
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text, send: send) {
                AddPhotosMenu("加入照片") { files in
                    for file in files { $photos.add(file) }
                }
            } attachments: {
                ForEach(inField) { photo in
                    AttachmentThumbnail(
                        photo.name, status: photo.status, remove: { photos.removeAll { $0.id == photo.id } }
                    ) {
                        picture(of: photo)
                    }
                }
            }
        }
    }

    private var inField: [ChosenPhoto] {
        photos.filter { photo in !sent.contains { $0.photos.contains(photo.id) } }
    }

    private func picture(of photo: ChosenPhoto) -> some View {
        Photo(nil, url: photo.url, aspectRatio: photo.proportions, isRounded: false)
    }

    private func send() {
        // Everything that the button to send is there for. Only spaces beside a photo are no words.
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        sent.append(Sent(text: words, photos: Set(inField.map(\.id))))
        text = ""
    }
}
