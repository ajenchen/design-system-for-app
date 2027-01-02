@testable import AppDesignSystem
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

    /// A `ProgressView` alone begins every line of its words at the left, and the circle above them stands in the middle.
    func testWordsBelowTheCircleStandInTheMiddle() throws {
        let words = "正在載入東館櫃台的器材"
        let centred = try lastLine(of: Color.clear.contentState(.loading(words)))
        XCTAssertLessThan(centred.upperBound - centred.lowerBound, 90, "The last line is full, so this proves nothing")
        XCTAssertEqual((centred.lowerBound + centred.upperBound) / 2, 80, accuracy: 3, "\(centred)")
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
