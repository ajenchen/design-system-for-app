@testable import AppDesignSystem
import Charts
import SwiftUI
import XCTest

/// What only the picture of a part shows. None of it needs a page of its own on a phone.
@MainActor
final class DrawnTests: XCTestCase {
    /// A row that loads does not know its state yet, so its tag is as grey as its picture.
    func testTagIsGreyWhileItLoads() throws {
        let tag = { (hue: Hue?, isLoading: Bool) throws -> Data? in
            let view = Tag("可借用", hue: hue).redacted(reason: isLoading ? .placeholder : [])
            return try XCTUnwrap(ImageRenderer(content: view).uiImage).pngData()
        }
        XCTAssertNotEqual(try tag(.green, false), try tag(nil, false), "The two do not differ, so this proves nothing")
        XCTAssertEqual(try tag(.green, true), try tag(nil, true))
    }

    /// The arrow of 回覆 points to where a line began, and that is the other side where people read from right to left.
    /// The symbol that is named after the left stays as it is.
    func testReplyTurnsWithTheLanguage() throws {
        let arrow = { (symbol: String, direction: LayoutDirection) throws -> Data? in
            let view = Image(systemName: symbol).font(.largeTitle).environment(\.layoutDirection, direction)
            return try XCTUnwrap(ImageRenderer(content: view).uiImage, symbol).pngData()
        }
        let (left, backward) = ("arrowshape.turn.up.left", "arrowshape.turn.up.backward")
        XCTAssertEqual(try arrow(left, .rightToLeft), try arrow(left, .leftToRight), "Then the other name is not needed")
        XCTAssertEqual(try arrow(backward, .leftToRight), try arrow(left, .leftToRight), "It is another arrow")
        XCTAssertNotEqual(try arrow(backward, .rightToLeft), try arrow(backward, .leftToRight))
    }

    /// iOS gives the colours and the shapes to the names that are in a chart, in their order. One that is alone there gets
    /// those of the first, unless the chart knows all the names.
    func testLineKeepsItsColourAndShape() throws {
        let all = ["圖書室", "木工坊", "攝影棚"], last = ["攝影棚"]
        let own = try lastPoint(of: all) { $0 }
        XCTAssertNotEqual(try lastPoint(of: last) { $0 }, own, "iOS keeps both, so the names are not needed")
        let coloured = try lastPoint(of: last) { $0.chartForegroundStyleScale(domain: all) }
        XCTAssertNotEqual(coloured, own, "iOS keeps the shape, so its names are not needed")
        let both = try lastPoint(of: last) {
            $0.chartForegroundStyleScale(domain: all).chartSymbolScale(domain: all)
        }
        XCTAssertEqual(both, own)
    }

    /// The point of 攝影棚 at the third of three places.
    private func lastPoint<Scaled: View>(of places: [String], scales: (AnyView) -> Scaled) throws -> Data? {
        let chart = Chart(places, id: \.self) { place in
            PointMark(x: .value("順序", place == "攝影棚" ? 3 : place == "木工坊" ? 2 : 1), y: .value("人次", 1))
                .foregroundStyle(by: .value("地點", place))
                .symbol(by: .value("地點", place))
                .symbolSize(900)
        }
        .chartXScale(domain: 0...4)
        .chartYScale(domain: 0...2)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .frame(width: 400, height: 100)
        let picture = try XCTUnwrap(ImageRenderer(content: scales(AnyView(chart))).cgImage)
        let point = try XCTUnwrap(picture.cropping(to: CGRect(x: 250, y: 0, width: 100, height: 100)))
        return UIImage(cgImage: point).pngData()
    }

    /// A `ProgressView` alone begins every line of its words at the left, and the circle above them stands in the middle.
    func testWordsBelowTheCircleStandInTheMiddle() throws {
        let words = "正在載入東館櫃台的器材"
        let centred = try lastLine(of: Color.clear.contentState(.loading(words)))
        XCTAssertLessThan(centred.upperBound - centred.lowerBound, 90, "The last line is full, so this proves nothing")
        XCTAssertEqual((centred.lowerBound + centred.upperBound) / 2, 80, accuracy: 3, "\(centred)")
    }

    /// The worst there can be is a name on a white photo that goes up to where the photo is not darker by itself.
    func testNameOnAPhotoCanBeReadWithIncreasedContrast() throws {
        XCTAssertLessThan(try leastContrastOfName(.normal), 4.5, "It is as clear by itself, so this proves nothing")
        XCTAssertGreaterThanOrEqual(try leastContrastOfName(.high), 4.5)
    }

    /// What white has at least against the ground behind the lines of a long name.
    private func leastContrastOfName(_ contrast: UIAccessibilityContrast) throws -> Double {
        let name = NameOnPhoto(name: String(repeating: "地下室的儲藏間", count: 7))
        // On black it is seen where the words are, and on white what is behind them.
        let words = try brightness(of: Color.black.overlay { name }, contrast)
        let ground = try brightness(of: Color.white.overlay { name }, contrast)
        let lines = words.indices.filter { (words[$0].max() ?? 0) > 0.7 }
        XCTAssertLessThan(try XCTUnwrap(lines.first), 90, "All words are below the middle, so this proves little")
        // Left of the words.
        let lightest = try XCTUnwrap(lines.map { ground[$0][7] }.max())
        let light = lightest <= 0.04045 ? lightest / 12.92 : pow((lightest + 0.055) / 1.055, 2.4)
        return 1.05 / (light + 0.05)
    }

    /// The rows of a picture of 180 by 180, and how bright each point of them is, from 0 to 1.
    private func brightness(of view: some View, _ contrast: UIAccessibilityContrast) throws -> [[Double]] {
        let side = 180
        let inCorner = view.frame(width: CGFloat(side), height: CGFloat(side))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
        let page = UIHostingController(rootView: inCorner)
        page.traitOverrides.accessibilityContrast = contrast
        let shown = try Shown(page: page)
        defer { shown.close() }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            page.view.drawHierarchy(in: page.view.bounds, afterScreenUpdates: true)
        }
        var points = [UInt8](repeating: 0, count: side * side * 4)
        let context = CGContext(
            data: &points, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        try XCTUnwrap(context).draw(try XCTUnwrap(picture.cgImage), in: CGRect(x: 0, y: 0, width: side, height: side))
        // Nothing here has a colour, so one of the three says it all.
        return (0..<side).map { y in (0..<side).map { x in Double(points[(y * side + x) * 4]) / 255 } }
    }

    /// From where to where the lowest line goes in a place 160 wide.
    private func lastLine(of view: some View) throws -> ClosedRange<CGFloat> {
        let renderer = ImageRenderer(content: view.frame(width: 160, height: 300).background(.white))
        let picture = try XCTUnwrap(renderer.cgImage)
        XCTAssertEqual(picture.width, 160)
        var grey = [UInt8](repeating: 255, count: 160 * picture.height)
        let context = CGContext(
            data: &grey, width: 160, height: picture.height, bitsPerComponent: 8, bytesPerRow: 160,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        )
        try XCTUnwrap(context).draw(picture, in: CGRect(x: 0, y: 0, width: 160, height: picture.height))
        let lowest = try XCTUnwrap(grey.lastIndex { $0 < 150 }) / 160
        let inked = (0..<160).filter { x in (lowest - 12...lowest).contains { grey[$0 * 160 + x] < 150 } }
        return CGFloat(try XCTUnwrap(inked.first))...CGFloat(try XCTUnwrap(inked.last) + 1)
    }
}
