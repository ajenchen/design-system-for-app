// Paints a few photos into a folder, in the colours of Catalog/Catalog/Components/Photo/Painting.swift.
//
//   xcrun swift scripts/ios/paint-photos.swift <folder>
import AppKit
import ImageIO

func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> CGColor {
    CGColor(srgbRed: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
}

/// The symbol, the sky at the top, the sky at the horizon and the ground.
let photos: [(String, CGColor, CGColor, CGColor)] = [
    ("tent.fill", rgb(120, 164, 214), rgb(250, 204, 168), rgb(48, 92, 92)),
    ("carrot.fill", rgb(168, 214, 236), rgb(236, 244, 220), rgb(84, 132, 64)),
    ("books.vertical.fill", rgb(206, 186, 160), rgb(244, 230, 208), rgb(104, 68, 50)),
    ("tree.fill", rgb(140, 200, 240), rgb(222, 242, 248), rgb(104, 160, 72)),
    ("camera.fill", rgb(70, 78, 92), rgb(176, 188, 204), rgb(48, 54, 66)),
    ("hammer.fill", rgb(236, 206, 164), rgb(250, 232, 204), rgb(150, 96, 54)),
]
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

for (index, (symbol, top, horizon, ground)) in photos.enumerated() {
    let context = CGContext(
        data: nil, width: 1200, height: 900, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    let sky = CGGradient(colorsSpace: space, colors: [horizon, top] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(
        sky, start: CGPoint(x: 0, y: 450), end: CGPoint(x: 0, y: 900), options: [.drawsBeforeStartLocation]
    )
    context.setFillColor(CGColor(gray: 1, alpha: 0.75))
    context.fillEllipse(in: CGRect(x: 319, y: 655, width: 130, height: 130))
    context.setFillColor(ground.copy(alpha: 0.55)!)
    context.fillEllipse(in: CGRect(x: -420, y: -270, width: 1320, height: 630))
    context.setFillColor(ground)
    context.fillEllipse(in: CGRect(x: 0, y: -288, width: 1800, height: 540))

    let white = NSImage.SymbolConfiguration(pointSize: 220, weight: .regular)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let picture = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(white) {
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        let size = picture.size
        picture.draw(
            in: CGRect(x: 540 - size.width / 2, y: 360 - size.height / 2, width: size.width, height: size.height)
        )
        NSGraphicsContext.current = nil
    }

    let file = folder.appendingPathComponent("\(index + 1).jpg") as CFURL
    let photo = CGImageDestinationCreateWithURL(file, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(photo, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(photo) else { fatalError("Photo \(index + 1) could not be written") }
}
