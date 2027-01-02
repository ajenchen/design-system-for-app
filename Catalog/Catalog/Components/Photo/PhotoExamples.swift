import AppDesignSystem
import SwiftUI

enum PhotoExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "states": PhotoStates()
        case "states-ios": NativePhotoStates()
        case "ratios": PhotoRatios()
        case "whole": WholePhoto()
        case "edges": WorkshopHeader()
        case "row": PhotosInRows()
        case "grid": Places()
        case "late": LatePhotos()
        default: MissingExample(id: id)
        }
    }
}

private extension URL {
    /// It is there, but it is no picture, like the page that some servers send instead of one.
    static let damaged: URL = {
        let url = URL.temporaryDirectory.appending(path: "damaged.png")
        try? Data("Not found".utf8).write(to: url)
        return url
    }()
}

private struct PhotoStates: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                LazyVGrid(columns: Array(repeating: GridItem(alignment: .top), count: 2)) {
                    captioned("正在載入") {
                        // From a server that never answers. iOS would redact the name that VoiceOver says too.
                        Photo("木工坊的工作桌", url: LateServer.neverThere, aspectRatio: 1)
                    }
                    captioned("照片來了") {
                        Photo(Painting.workshop.description, url: Painting.workshop.file(), aspectRatio: 1)
                    }
                    captioned("沒有照片") {
                        Photo("木工坊", url: nil, aspectRatio: 1)
                    }
                    captioned("無法載入") {
                        Photo("東館的工具牆", url: .damaged, aspectRatio: 1)
                    }
                }
                captioned("無法載入，位置比較大") {
                    Photo("屋頂菜園", url: .damaged, aspectRatio: 3 / 2)
                }
            }
            .scenePadding(.vertical)
            .pageMargins()
        }
        .loading(with: LateServer.session)
    }

    private func captioned(_ caption: String, @ViewBuilder photo: () -> some View) -> some View {
        VStack(alignment: .leading) {
            photo()
            Text(caption)
        }
    }
}

/// Only iOS, to compare: what `AsyncImage` shows by itself without an address and when the picture did not load, and
/// the words that iOS has for a page, as small as in `PhotoStates`.
private struct NativePhotoStates: View {
    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(), count: 2)) {
                AsyncImage(url: nil).aspectRatio(1, contentMode: .fit)
                AsyncImage(url: .damaged).aspectRatio(1, contentMode: .fit)
                Color.clear.aspectRatio(1, contentMode: .fit).overlay {
                    ContentUnavailableView {
                        Label("無法載入照片", systemImage: "exclamationmark.triangle")
                    } actions: {
                        Button("再試一次") {}
                    }
                    .fixedSize()
                }
            }
            .scenePadding()
        }
    }
}

private struct PhotoRatios: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                captioned("16:9") {
                    Photo(Painting.stars.description, url: Painting.stars.file(), aspectRatio: 16 / 9)
                }
                captioned("4:3") {
                    Photo(Painting.stars.description, url: Painting.stars.file(), aspectRatio: 4 / 3)
                }
                captioned("1:1") {
                    Photo(Painting.stars.description, url: Painting.stars.file(), aspectRatio: 1)
                }
            }
            .scenePadding(.vertical)
            .pageMargins()
        }
    }

    private func captioned(_ caption: String, @ViewBuilder photo: () -> some View) -> some View {
        VStack(alignment: .leading) {
            photo()
            Text(caption)
        }
    }
}

private struct WholePhoto: View {
    var body: some View {
        Photo(
            Painting.camp.description, url: Painting.camp.file(upright: true), aspectRatio: nil, contentMode: .fit
        )
    }
}

private struct WorkshopHeader: View {
    @State private var path = [Painting.stars]

    private let workshops: [(painting: Painting, about: String)] = [
        (.stars, "每週五晚上七點在圖書室集合。帶一件外套，我們到屋頂看星星。望遠鏡由中心準備，自己有雙筒望遠鏡也可以帶來。"),
        (.garden, "每週六早上九點在屋頂菜園集合。戴一頂帽子，我們一起鬆土、種菜苗。工具由中心準備，收成的時候一起分。"),
        (.workshop, "每週日下午兩點在木工坊集合。穿不怕弄髒的衣服，我們做一張可以帶回家的小板凳。木板和工具由中心準備。"),
    ]

    var body: some View {
        NavigationStack(path: $path) {
            List(workshops, id: \.painting) { NavigationLink($0.painting.description, value: $0.painting) }
                .navigationTitle("工作坊")
                .navigationDestination(for: Painting.self, destination: page)
        }
    }

    private func page(_ painting: Painting) -> some View {
        ScrollView {
            VStack(alignment: .leading) {
                Photo(painting.description, url: painting.file(), aspectRatio: 4 / 3, isRounded: false)
                    .backgroundExtensionEffect()
                Text(workshops.first { $0.painting == painting }?.about ?? "")
                    .pageMargins()
            }
        }
        // The photo begins at the top of the screen, and the buttons float on it.
        .ignoresSafeArea(edges: .top)
        .toolbar {
            ToolbarItem {
                ShareLink(item: URL(string: "https://example.com/workshops/\(painting.id)")!)
            }
        }
    }
}

private struct PhotosInRows: View {
    var body: some View {
        List {
            ItemRow("認識春天的星座", subtitle: "圖書室") { thumbnail(nil, Painting.stars.file()) }
            ItemRow("在陽台種菜", subtitle: "屋頂菜園") { thumbnail(nil, Painting.garden.file()) }
            ItemRow("做一個書架", subtitle: "還沒有照片") { thumbnail("木工坊", nil) }
        }
        // As `contacts-list`, and the playlists in Music: https://support.apple.com/zh-tw/guide/iphone/iph850be8527/ios
        .listStyle(.plain)
    }

    private func thumbnail(_ description: String?, _ url: URL?) -> some View {
        Photo(description, url: url, aspectRatio: 1).frame(width: 64)
    }
}

private struct Places: View {
    private let places: [(name: String, painting: Painting?)] = [
        // More than one line, on a photo and on the place of one that is not there.
        ("木工坊和放大型工具的房間", .workshop), ("攝影棚", .studio), ("屋頂菜園", .garden), ("陶藝教室和窯", .kiln),
        ("圖書室", .library),
        ("地下室的儲藏間和腳踏車停放區", nil),
    ]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// As the albums in Photos: two in a row on every iPhone, four on an upright iPad and on an iPhone Duo that is open and
    /// held sideways, with a little more space between them there: `photos-collections-albums`. At the largest sizes one on
    /// an iPhone: `photos-collections-largest-scrolled`. That is the room on the narrowest, 320 without the margins.
    private var least: CGFloat {
        if dynamicTypeSize.isAccessibilitySize { return 288 }
        return horizontalSizeClass == .regular ? 165 : 130
    }
    private var gap: CGFloat { horizontalSizeClass == .regular ? 10 : 8 }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: least), spacing: gap)], spacing: gap) {
                    ForEach(places, id: \.name) { place in
                        NavigationLink(value: place.name) {
                            Photo(nil, url: place.painting?.file(), aspectRatio: 1, name: place.name).photoInButton()
                        }
                    }
                }
                .scenePadding(.vertical)
                .pageMargins()
            }
            .navigationTitle("場地")
            .navigationDestination(for: String.self) { Text($0) }
        }
    }
}
