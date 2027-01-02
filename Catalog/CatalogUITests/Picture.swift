import SpecRecorderTesting
import UIKit
import XCTest

/// The pixels of a screenshot, measured in points.
struct Picture {
    private let bytes: [UInt8]
    private let width: Int
    private let height: Int
    private let scale: CGFloat

    /// Of any device. An app has no picture of itself on an open iPhone Duo.
    @MainActor init(_ recorder: ScreenRecorder) throws {
        try self.init(XCTUnwrap(UIImage(data: recorder.settledPicture())), width: recorder.screen.width)
    }

    init(_ image: UIImage, width points: CGFloat) throws {
        let picture = try XCTUnwrap(image.cgImage)
        width = picture.width
        height = picture.height
        scale = CGFloat(picture.width) / points
        var bytes = [UInt8](repeating: 0, count: picture.width * picture.height * 4)
        let context = CGContext(
            data: &bytes, width: picture.width, height: picture.height, bitsPerComponent: 8,
            bytesPerRow: picture.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        try XCTUnwrap(context).draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        self.bytes = bytes
    }

    /// What is drawn there, from left to right, in pieces with a gap between them. The ground is what the frame has at
    /// the middle of its left edge.
    func pieces(in frame: CGRect) -> [CGRect] {
        let columns = max(0, Int(frame.minX * scale))..<min(width, Int(frame.maxX * scale))
        let rows = max(0, Int(frame.minY * scale))..<min(height, Int(frame.maxY * scale))
        guard let left = columns.first, let middle = rows.dropFirst(rows.count / 2).first else { return [] }
        let ground = color(left, middle)
        var pieces: [CGRect] = []
        for x in columns {
            let drawn = rows.filter { y in zip(color(x, y), ground).contains { abs(Int($0) - Int($1)) > 24 } }
            // A line between two rows is no piece.
            guard let top = drawn.first, let bottom = drawn.last, drawn.count > 3 else { continue }
            let column = CGRect(x: x, y: top, width: 1, height: bottom - top + 1)
            if let last = pieces.last, column.minX - last.maxX < 6 * scale {
                pieces[pieces.count - 1] = last.union(column)
            } else {
                pieces.append(column)
            }
        }
        return pieces.map {
            CGRect(x: $0.minX / scale, y: $0.minY / scale, width: $0.width / scale, height: $0.height / scale)
        }
    }

    /// Something of one colour between two heights.
    struct Run {
        var top: CGFloat
        var height: CGFloat
        /// Red, green and blue, from 0 to 255.
        var color: [UInt8]

        var bottom: CGFloat { top + height }
        /// Not only black, white and grey.
        var isColored: Bool { Int(color.max() ?? 0) - Int(color.min() ?? 0) > 80 }
        var isBlack: Bool { (color.max() ?? 0) < 60 }
    }

    /// What lies below each other at one place, from the top. An edge between two of them can be a run of its own, one
    /// pixel high.
    func runs(at x: CGFloat, from top: CGFloat, to bottom: CGFloat) -> [Run] {
        var runs: [Run] = []
        let column = min(width - 1, max(0, Int(x * scale)))
        for y in max(0, Int(top * scale))..<min(height, Int(bottom * scale)) {
            let here = Array(color(column, y))
            if let last = runs.last, !zip(here, last.color).contains(where: { abs(Int($0) - Int($1)) > 24 }) {
                // The first pixel has something of what is above it.
                if last.height < 1.5 / scale { runs[runs.count - 1].color = here }
                runs[runs.count - 1].height += 1 / scale
            } else {
                runs.append(Run(top: CGFloat(y) / scale, height: 1 / scale, color: here))
            }
        }
        return runs
    }

    /// How much the words in the frame stand out: of what covers most of it, and the pixel that differs most from it.
    /// https://www.w3.org/TR/WCAG21/#dfn-contrast-ratio
    func contrast(in frame: CGRect) -> CGFloat {
        let colors = colors(in: frame)
        guard let ground = ground(of: colors).map(luminance) else { return 1 }
        return colors.keys.map(luminance).map { (max($0, ground) + 0.05) / (min($0, ground) + 0.05) }.max() ?? 1
    }

    /// Whether most of the frame is darker than a grey in the middle.
    func isDark(in frame: CGRect) -> Bool {
        guard let ground = ground(of: colors(in: frame)) else { return false }
        return luminance(ground) < 0.18
    }

    /// Whether something there has a colour, and not only black, white and grey.
    func isColored(in frame: CGRect) -> Bool {
        colors(in: frame).contains { color, pixels in pixels > 2 && Int(color.max() ?? 0) - Int(color.min() ?? 0) > 80 }
    }

    /// How many pixels have each colour.
    private func colors(in frame: CGRect) -> [[UInt8]: Int] {
        let columns = max(0, Int(frame.minX * scale))..<min(width, Int(frame.maxX * scale))
        let rows = max(0, Int(frame.minY * scale))..<min(height, Int(frame.maxY * scale))
        return Dictionary(rows.flatMap { y in columns.map { (Array(color($0, y)), 1) } }, uniquingKeysWith: +)
    }

    private func ground(of colors: [[UInt8]: Int]) -> [UInt8]? {
        colors.max { $0.value < $1.value }?.key
    }

    private func luminance(_ color: [UInt8]) -> CGFloat {
        zip(color, [0.2126, 0.7152, 0.0722]).reduce(CGFloat(0)) { sum, part in
            let value = CGFloat(part.0) / 255
            return sum + (value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)) * part.1
        }
    }

    private func color(_ x: Int, _ y: Int) -> ArraySlice<UInt8> {
        bytes[(y * width + x) * 4..<(y * width + x) * 4 + 3]
    }
}
