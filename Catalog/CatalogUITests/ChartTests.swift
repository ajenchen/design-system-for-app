import SpecRecorderTesting
import XCTest

/// What iOS draws of a chart, in its pixels. For the tree of a test a chart is one thing.
@MainActor
final class ChartTests: XCTestCase {
    private struct Bar {
        /// From the top, without the black shapes.
        let parts: [Picture.Run]
        /// How many parts have a shape.
        let shapes: Int
        let middle: CGFloat
    }

    /// The bars from left to right. The lowest part of each is higher than anything in the legend below it, also where its
    /// shape cuts it in two.
    private func bars(_ recorder: ScreenRecorder) throws -> [Bar] {
        let picture = try Picture(recorder), window = recorder.app.window.frame
        let top = recorder.app.navigationBars.firstMatch.frame.maxY
        func parts(at x: CGFloat) -> [Picture.Run] {
            let runs = picture.runs(at: x, from: top, to: window.maxY).filter { $0.height >= 0.9 && $0.isColored }
            guard let lowest = runs.lastIndex(where: { $0.height > 20 }) else { return [] }
            return Array(runs[...lowest])
        }
        let columns = Array(stride(from: window.minX + 20, to: window.maxX - 20, by: 1))
        var groups: [[CGFloat]] = []
        for x in columns where !parts(at: x).isEmpty {
            let isNext = groups.last?.last.map { x - $0 < 1.5 } ?? false
            if isNext { groups[groups.count - 1].append(x) } else { groups.append([x]) }
        }
        return groups.filter { $0.count > 10 }.map { bar in
            let sides = parts(at: bar[4]), middle = (bar[0] + bar[bar.count - 1]) / 2
            let black = picture.runs(at: middle, from: (sides.first?.top ?? 0) - 8, to: sides.last?.bottom ?? 0)
                .filter { $0.isBlack && $0.height > 2 }
            return Bar(parts: sides, shapes: black.count, middle: middle)
        }
    }

    /// Between the parts of a bar stands a gap, and a part has its shape only where there is room for it: in the second
    /// month few things were borrowed for the stars. In the first month none were for the garden, and the garden keeps the
    /// third colour of iOS. With the largest text the legend has more lines, and the bars stay as high as before.
    func testPartsOfABarAreApart() throws {
        let name = "chart-stacked"
        try skipUnlessWanted(name, in: "Chart")
        let recorder = try ScreenRecorder("\(name)-measured", scene: "Chart/stacked")
        XCTAssertTrue(recorder.app.staticTexts["四個主題每個月的借用"].waitForExistence(timeout: 10))
        let usual = try bars(recorder)
        print("STACKED \(usual)")
        XCTAssertEqual(usual.map(\.parts.count), [3, 4, 4, 4], "The parts of each month")
        XCTAssertEqual(usual.map(\.shapes), [3, 3, 4, 4], "The shapes in them")
        for (month, bar) in usual.enumerated() {
            for (upper, lower) in zip(bar.parts, bar.parts.dropFirst()) {
                XCTAssertGreaterThan(lower.top - upper.bottom, 0.6, "Bar \(month): no gap at \(upper.bottom)")
            }
        }
        // From below: 攝影, 露營, 園藝, 天文.
        let colors = [UIColor.systemBlue, .systemGreen, .systemOrange, .systemPurple]
        for (part, color) in zip(try XCTUnwrap(usual.last).parts.reversed(), colors) {
            var (red, green, blue) = (CGFloat(0), CGFloat(0), CGFloat(0))
            color.getRed(&red, green: &green, blue: &blue, alpha: nil)
            for (seen, given) in zip(part.color, [red, green, blue]) {
                XCTAssertEqual(CGFloat(seen), given * 255, accuracy: 12, "\(part) is not \(color)")
            }
        }
        try recorder.restart(.largest)
        XCTAssertTrue(recorder.app.staticTexts["四個主題每個月的借用"].waitForExistence(timeout: 10))
        let largest = try bars(recorder)
        print("STACKED largest \(largest)")
        let before = try XCTUnwrap(usual.last?.parts.last), after = try XCTUnwrap(largest.last?.parts.last)
        XCTAssertEqual(after.height, before.height, accuracy: 1, "As high as with the usual text")
        try recorder.finish()
    }

    /// Above the bar of the chosen day stands a grey line. In the colour of the bar it would be a part of it.
    func testLineOfTheChosenDayIsNoPartOfItsBar() throws {
        let name = "chart-chosen"
        try skipUnlessWanted(name, in: "Chart")
        let recorder = try ScreenRecorder("\(name)-measured", scene: "Chart/chosen")
        XCTAssertTrue(recorder.app.staticTexts["借出的器材"].waitForExistence(timeout: 10))
        let days = try bars(recorder), picture = try Picture(recorder)
        XCTAssertEqual(days.count, 7, "\(days)")
        let bar = try XCTUnwrap(days.dropFirst(5).first), top = try XCTUnwrap(bar.parts.first).top
        // The line is one or two points wide.
        let above = stride(from: bar.middle - 1.5, through: bar.middle + 1.5, by: 0.5).map { x in
            picture.runs(at: x, from: top - 12, to: top + 12)
        }
        print("CHOSEN DAY \(bar), above it \(above)")
        for runs in above {
            let start = try XCTUnwrap(runs.first { $0.isColored }, "No bar").top
            XCTAssertEqual(start, top, accuracy: 0.7, "The line has the colour of the bar")
        }
        let isThere = above.contains { $0.contains { !$0.isColored && $0.height > 8 && ($0.color.max() ?? 255) < 245 } }
        XCTAssertTrue(isThere, "No line")
        try recorder.finish()
    }
}
