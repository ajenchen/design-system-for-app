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

    /// What iOS would show large for the words and for the button above the tabs, when somebody holds them at a size for
    /// accessibility.
    func testLargeContentAboveTheTabs() throws {
        print("LARGE enabled: \(UILargeContentViewerInteraction.isEnabled)")
        for isTold in [false, true] {
            let places = Places()
            let page = UIHostingController(rootView: TabsWithGuide(isTold: isTold, places: places))
            page.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
            let shown = try Shown(page: page)
            defer { shown.close() }
            for name in ["words", "button"] {
                guard let place = places.frames[name] else {
                    print("LARGE told \(isTold), \(name): not on the page")
                    continue
                }
                let items = itemsToEnlarge(at: CGPoint(x: place.midX, y: place.midY), in: shown)
                print("LARGE told \(isTold), \(name) at \(place): \(items)")
            }
        }
    }

    private func itemsToEnlarge(at point: CGPoint, in shown: Shown) -> [String] {
        var items: [String] = []
        for view in shown.all(UIView.self) {
            let place = view.convert(point, from: nil)
            guard view.bounds.contains(place) else { continue }
            for case let interaction as UILargeContentViewerInteraction in view.interactions {
                let found = interaction.delegate?.largeContentViewerInteraction?(interaction, itemAt: place) as Any?
                let item = found as? any UILargeContentViewerItem
                let words = item?.largeContentTitle ?? "nothing", hasPicture = item?.largeContentImage != nil
                items.append("\(type(of: view)) says \(words), picture \(hasPicture)")
            }
        }
        return items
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

/// The tabs of `tabbar-accessory`, with the words and the button of its audio guide.
private struct TabsWithGuide: View {
    let isTold: Bool
    let places: Places

    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") { List { Text("投影機") } }
            Tab("課程", systemImage: "book") { List { Text("木工入門") } }
        }
        .tabViewBottomAccessory {
            HStack {
                Text("語音導覽：認識月球")
                    .lineLimit(1)
                    .accessibilityShowsLargeContentViewer()
                    .told("words", to: places)
                Spacer()
                if isTold {
                    button.accessibilityShowsLargeContentViewer { Label("暫停", systemImage: "pause.fill") }
                } else {
                    button
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal)
        }
    }

    private var button: some View {
        Button("暫停", systemImage: "pause.fill") {}
            .labelStyle(.iconOnly)
            .touchTarget()
            .told("button", to: places)
    }
}
