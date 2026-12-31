import AppDesignSystem
import SwiftUI
import UIKit

/// Pictures painted in code, because the catalog contains no photos. They are files too, like those an app downloads.
enum Painting: String, CaseIterable, Identifiable {
    case stars, camp, garden, workshop, kiln, stage, studio, library, picnic, lanterns, river, seeds

    var id: String { rawValue }

    var description: String {
        switch self {
        case .stars: "山上的星空，望遠鏡對著月亮"
        case .camp: "湖邊的帳篷，天剛亮"
        case .garden: "屋頂菜園的菜苗"
        case .workshop: "木工坊的工作桌"
        case .kiln: "剛出爐的麵包"
        case .stage: "活動中心的舞台"
        case .studio: "攝影棚的相機和燈"
        case .library: "圖書室的書架"
        case .picnic: "樹下的野餐桌"
        case .lanterns: "點亮的露營燈"
        case .river: "河邊的獨木舟"
        case .seeds: "剛發芽的種子"
        }
    }

    /// The painting as a file: Quick Look shows its name. An upright one is what a phone held upright takes.
    @MainActor
    func file(upright: Bool = false) -> URL {
        let url = URL.temporaryDirectory.appending(path: "\(description)\(upright ? "，直的" : "").png")
        guard !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return url }
        let size = upright ? CGSize(width: 900, height: 1200) : CGSize(width: 1200, height: 900)
        let painting = PaintingCanvas(painting: self).frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: painting)
        try? renderer.uiImage?.pngData()?.write(to: url)
        return url
    }

    @MainActor
    func image() -> Image {
        UIImage(contentsOfFile: file().path(percentEncoded: false)).map { Image(uiImage: $0) }
            ?? Image(systemName: symbol)
    }

    fileprivate var symbol: String {
        switch self {
        case .stars: "moon.stars.fill"
        case .camp: "tent.fill"
        case .garden: "carrot.fill"
        case .workshop: "hammer.fill"
        case .kiln: "birthday.cake.fill"
        case .stage: "music.microphone"
        case .studio: "camera.fill"
        case .library: "books.vertical.fill"
        case .picnic: "tree.fill"
        case .lanterns: "flame.fill"
        case .river: "sailboat.fill"
        case .seeds: "leaf.fill"
        }
    }

    /// Sky at the top, sky at the horizon, ground.
    fileprivate var colors: (Color, Color, Color) {
        switch self {
        case .stars: (rgb(20, 24, 64), rgb(72, 66, 140), rgb(18, 22, 44))
        case .camp: (rgb(120, 164, 214), rgb(250, 204, 168), rgb(48, 92, 92))
        case .garden: (rgb(168, 214, 236), rgb(236, 244, 220), rgb(84, 132, 64))
        case .workshop: (rgb(236, 206, 164), rgb(250, 232, 204), rgb(150, 96, 54))
        case .kiln: (rgb(250, 214, 150), rgb(255, 238, 206), rgb(188, 108, 52))
        case .stage: (rgb(64, 24, 72), rgb(196, 64, 116), rgb(40, 20, 48))
        case .studio: (rgb(70, 78, 92), rgb(176, 188, 204), rgb(48, 54, 66))
        case .library: (rgb(206, 186, 160), rgb(244, 230, 208), rgb(104, 68, 50))
        case .picnic: (rgb(140, 200, 240), rgb(222, 242, 248), rgb(104, 160, 72))
        case .lanterns: (rgb(30, 34, 60), rgb(228, 138, 60), rgb(34, 30, 40))
        case .river: (rgb(150, 206, 224), rgb(230, 244, 240), rgb(44, 116, 148))
        case .seeds: (rgb(214, 232, 190), rgb(244, 248, 226), rgb(112, 80, 56))
        }
    }

    private func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red / 255, green: green / 255, blue: blue / 255)
    }
}

private struct PaintingCanvas: View {
    let painting: Painting

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let (top, horizon, ground) = painting.colors
            ZStack {
                LinearGradient(colors: [top, horizon], startPoint: .top, endPoint: .center)
                // On the left, because the button that removes a photo lies on its right corner.
                Circle()
                    .fill(.white.opacity(0.75))
                    .frame(width: 130)
                    .position(x: size.width * 0.32, y: size.height * 0.2)
                Ellipse()
                    .fill(ground.opacity(0.55))
                    .frame(width: size.width * 1.1, height: size.height * 0.7)
                    .position(x: size.width * 0.2, y: size.height * 0.95)
                Ellipse()
                    .fill(ground)
                    .frame(width: size.width * 1.5, height: size.height * 0.6)
                    .position(x: size.width * 0.75, y: size.height * 1.02)
                Image(systemName: painting.symbol)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white.gradient)
                    .frame(width: 300, height: 300)
                    .position(x: size.width * 0.45, y: size.height * 0.6)
            }
        }
    }
}
