@testable import AppDesignSystem
import os
import SwiftUI
import XCTest

/// Which way loads a photo exactly once when its page comes back. Only for a trial.
@MainActor
final class PhotoTrialTests: XCTestCase {
    private let url = URL(string: "https://trial.example/person.png")
    private enum Place: String, CaseIterable { case push, pushShort, pushAnimated, list, failsTwice }

    func testWays() throws {
        for scene in Place.allCases {
            for way in TrialWay.allCases {
                var counts = [Int: Int](), seen = 0, told = 0
                let times = scene == .push ? 16 : 7
                for number in 0..<times {
                    let result = try once(way, scene)
                    counts[result, default: 0] += 1
                    if Journal.hasPicture { seen += 1 }
                    if number == 0 || (result != (scene == .failsTwice ? 3 : 2) || !Journal.hasPicture) && told < 3 {
                        if number > 0 { told += 1 }
                        print("\nTRIAL events \(way) \(scene.rawValue) \(number): \(Journal.text)")
                    }
                }
                let asked = counts.sorted { $0.key < $1.key }.map { "\($0.key) asked ×\($0.value)" }.joined(separator: ", ")
                print("\nTRIAL sum \(way) \(scene.rawValue): \(asked); picture in \(seen) of \(times)")
            }
        }
    }

    private func once(_ way: TrialWay, _ scene: Place) throws -> Int {
        Journal.begin(fails: scene == .failsTwice ? 2 : 1)
        let photo = TrialPhoto(url: url, way: way).asksTrialServer().frame(width: 60, height: 60)
        let page: AnyView = scene == .list
            ? AnyView(List { photo; ForEach(0..<80) { Text("第\($0)列") } })
            : AnyView(photo)
        let pages = UINavigationController(rootViewController: UIHostingController(rootView: page))
        let shown = try Shown(page: pages)
        _ = Shown.waits(2) { Journal.asked == 1 }
        Shown.wait(0.2)
        for turn in 0..<(scene == .failsTwice ? 2 : 1) {
            Journal.add("leave")
            if scene == .list {
                let list = try XCTUnwrap(shown.all(UICollectionView.self).first)
                list.setContentOffset(CGPoint(x: 0, y: 2500), animated: false)
                Shown.wait(0.4)
                Journal.add("back")
                list.setContentOffset(CGPoint(x: 0, y: -list.adjustedContentInset.top), animated: false)
            } else {
                pages.pushViewController(UIViewController(), animated: scene == .pushAnimated)
                Shown.wait(scene == .pushAnimated ? 0.9 : scene == .pushShort ? 0.03 : 0.5)
                Journal.add("back")
                pages.popViewController(animated: scene == .pushAnimated)
            }
            _ = Shown.waits(2) { Journal.asked >= turn + 2 }
            Shown.wait(0.4)
        }
        shown.close()
        return Journal.asked
    }

    /// The test that was red, as it is, as often as it takes to see it red again.
    func testAgainAndAgain() throws {
        for number in 0..<14 {
            for name in ["Avatar", "Photo"] {
                Journal.begin(fails: 1)
                let view = name == "Avatar" ? AnyView(Avatar(.url(url, name: "林怡君"))) : AnyView(Photo("觀星營", url: url, aspectRatio: 1))
                let pages = UINavigationController(rootViewController: UIHostingController(
                    rootView: view.asksTrialServer()
                ))
                let shown = try Shown(page: pages)
                _ = Shown.waits { Journal.asked == 1 }
                Shown.wait(0.5)
                Journal.add("leave")
                pages.pushViewController(UIViewController(), animated: false)
                Shown.wait(0.5)
                Journal.add("back")
                pages.popViewController(animated: false)
                _ = Shown.waits(4) { Journal.asked == 2 }
                Shown.wait(0.5)
                print("\nTRIAL again \(name) \(number): asked \(Journal.asked)\(Journal.asked == 2 ? "" : " " + Journal.text)")
                shown.close()
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func asksTrialServer() -> some View {
        if #available(iOS 27, *) { asyncImageURLSession(TrialServer.session) } else { self }
    }
}

enum TrialWay: CaseIterable { case ios, today, renewed, atOnce }

/// What happened, in thousandths of a second.
enum Journal {
    private struct State {
        var start = Date.now, events = [String](), asked = 0, fails = 1, hasPicture = false
    }

    private static let state = OSAllocatedUnfairLock(initialState: State())
    static var asked: Int { state.withLock { $0.asked } }
    static var hasPicture: Bool { state.withLock { $0.hasPicture } }
    static var text: String { state.withLock { $0.events.joined(separator: " · ") } }
    static func begin(fails: Int) { state.withLock { $0 = State(fails: fails) } }
    static func add(_ event: String) {
        state.withLock { $0.events.append("\(Int(Date.now.timeIntervalSince($0.start) * 1000)) \(event)") }
    }

    /// Says whether this one fails.
    static func ask() -> Bool {
        let (number, fails) = state.withLock { state in
            state.asked += 1
            return (state.asked, state.fails)
        }
        add("ASKED \(number)")
        return number <= fails
    }

    static func phase(_ phase: AsyncImagePhase) -> Bool {
        let name = phase.error.map { "failed \(($0 as? URLError)?.code.rawValue ?? 0)" } ?? (phase.image == nil ? "empty" : "picture")
        state.withLock { $0.hasPicture = name == "picture" }
        add(name)
        return true
    }
}

struct TrialPhoto: View {
    let url: URL?
    let way: TrialWay

    @State private var attempt = 0
    @State private var wasAway = false
    @State private var hasFailed = false

    var body: some View {
        switch way {
        case .ios: AsyncImage(url: url) { Told(phase: $0) }
        case .today: today
        case .renewed: renewed
        case .atOnce: atOnce
        }
    }

    private var today: some View {
        AsyncImage(url: url) { phase in
            if phase.error != nil {
                Told(phase: phase)
                    .onAppear { Journal.add("words appear away=\(wasAway)") }
                    .task {
                        Journal.add("task away=\(wasAway)")
                        guard wasAway else { return }
                        wasAway = false
                        try? await Task.sleep(for: .seconds(0.1))
                        Journal.add("task ends, stopped=\(Task.isCancelled)")
                        if !Task.isCancelled { attempt += 1 }
                    }
            } else {
                Told(phase: phase)
            }
        }
        .id(attempt)
        .onDisappear {
            Journal.add("gone")
            wasAway = true
        }
    }

    /// What failed begins anew as soon as it is gone, so that it comes back as a photo that nobody has asked for.
    private var renewed: some View {
        AsyncImage(url: url) { phase in
            Told(phase: phase).onChange(of: phase.error == nil, initial: true) { hasFailed = phase.error != nil }
        }
        .id(attempt)
        .onDisappear {
            Journal.add("gone failed=\(hasFailed)")
            if hasFailed {
                hasFailed = false
                attempt += 1
            }
        }
    }

    /// What failed begins anew as soon as it is back, seen from outside of the photo.
    private var atOnce: some View {
        AsyncImage(url: url) { phase in
            Told(phase: phase).onChange(of: phase.error == nil, initial: true) { hasFailed = phase.error != nil }
        }
        .id(attempt)
        .onAppear {
            Journal.add("back failed=\(hasFailed) away=\(wasAway)")
            if wasAway, hasFailed { attempt += 1 }
            wasAway = false
        }
        .onDisappear {
            Journal.add("gone")
            wasAway = true
        }
    }
}

private struct Told: View {
    let phase: AsyncImagePhase

    var body: some View {
        let isTold = Journal.phase(phase)
        Color.blue.opacity(isTold ? 1 : 0)
    }
}

private final class TrialServer: URLProtocol {
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [TrialServer.self]
        return URLSession(configuration: configuration)
    }()
    private static let picture = Data(
        base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMwaPgPAAKTAbCN+Ty9AAAAAElFTkSuQmCC"
    )

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "trial.example" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if Journal.ask() {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
        } else if let url = request.url, let picture = Self.picture,
                  let answer = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "image/png"]) {
            client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: picture)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() { Journal.add("request over") }
}
