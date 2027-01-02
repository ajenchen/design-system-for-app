@testable import AppDesignSystem
import SwiftUI
import XCTest

/// Trial, not for the work branch. Writes down what nobody knows yet, and judges nothing.
@MainActor
final class TrialTests: XCTestCase {
    /// Does a colour inside another text see that its row is blue, from the start and when it becomes so later?
    func testColourInsideAText() throws {
        for kind in Mark.Kind.allCases {
            for (state, isBlue) in [("plain", false), ("blue", true), ("turned blue", false)] {
                let page = UIHostingController(rootView: Mark(kind: kind, isBlue: isBlue))
                let shown = try Shown(page: page)
                defer { shown.close() }
                if state == "turned blue" {
                    page.rootView = Mark(kind: kind, isBlue: true)
                    Shown.wait(0.5)
                }
                let counts = try colours(of: page.view)
                print("INSIDE \(kind.rawValue), \(state): \(counts)")
            }
        }
    }

    /// What iOS shows large for the button above the tabs, when somebody holds it at a size for accessibility.
    func testLargeContentOfAButton() throws {
        for isTold in [false, true] {
            let page = UIHostingController(rootView: PlayButton(isTold: isTold))
            page.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
            let shown = try Shown(page: page)
            defer { shown.close() }
            var count = 0
            for view in shown.all(UIView.self) {
                for case let interaction as UILargeContentViewerInteraction in view.interactions {
                    count += 1
                    let middle = CGPoint(x: shown.window.bounds.midX, y: shown.window.bounds.midY)
                    let place = view.convert(middle, from: shown.window)
                    let item = interaction.delegate?.largeContentViewerInteraction?(interaction, itemAt: place)
                    let (title, hasImage) = (item?.largeContentTitle ?? "nothing", item?.largeContentImage != nil)
                    print("LARGE told \(isTold): \(type(of: view)) says \(title), image \(hasImage)")
                }
            }
            print("LARGE told \(isTold): \(count) interactions")
        }
    }

    /// How many points of the picture have each colour.
    private func colours(of view: UIView) throws -> [String: Int] {
        let side = 200
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        var points = [UInt8](repeating: 0, count: side * side * 4)
        let context = CGContext(
            data: &points, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        // Only the middle, where the mark is.
        let whole = CGRect(
            x: CGFloat(side) / 2 - view.bounds.midX, y: CGFloat(side) / 2 - view.bounds.midY,
            width: view.bounds.width, height: view.bounds.height
        )
        try XCTUnwrap(context).draw(try XCTUnwrap(picture.cgImage), in: whole)
        var counts: [String: Int] = [:]
        for at in stride(from: 0, to: points.count, by: 4) {
            let (red, green, blue) = (Int(points[at]), Int(points[at + 1]), Int(points[at + 2]))
            let name = if min(red, green, blue) > 230 { "white" } else if max(red, green, blue) < 40 { "black" }
                else if red > green + 60, red > blue + 60 { "red" } else if blue > red + 60 { "blue" } else { "other" }
            counts[name, default: 0] += 1
        }
        return counts
    }
}

private struct WhiteOnBlue: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.backgroundProminence == .increased ? .white : .red
    }
}

private struct Mark: View {
    enum Kind: String, CaseIterable {
        case alone, inside, tokenAlone = "token alone", tokenInside = "token inside"
    }

    let kind: Kind
    let isBlue: Bool

    var body: some View {
        text
            .font(.system(size: 80))
            .foregroundStyle(.white)
            .frame(width: 200, height: 200)
            .background(.blue)
            .environment(\.backgroundProminence, isBlue ? .increased : .standard)
    }

    private var text: Text {
        let mark = Text(Image(systemName: "square.fill"))
        switch kind {
        case .alone: return mark.foregroundStyle(WhiteOnBlue())
        case .inside: return Text("\(mark.foregroundStyle(WhiteOnBlue()))")
        case .tokenAlone: return mark.foregroundStyle(ColorToken.errorText)
        case .tokenInside: return Text("\(mark.foregroundStyle(ColorToken.errorText))")
        }
    }
}

private struct PlayButton: View {
    let isTold: Bool

    var body: some View {
        if isTold {
            button.accessibilityShowsLargeContentViewer { Label("暫停", systemImage: "pause.fill") }
        } else {
            button
        }
    }

    private var button: some View {
        Button("暫停", systemImage: "pause.fill") {}.labelStyle(.iconOnly).touchTarget()
    }
}
