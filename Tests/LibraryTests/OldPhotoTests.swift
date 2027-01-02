@testable import AppDesignSystem
import os
import SwiftUI
import XCTest

/// A photo that could not be loaded is asked for again, without anybody doing something.
@MainActor
final class OldPhotoTests: XCTestCase {
    private let url = URL(string: "https://photos.example/person.png")

    override func setUp() async throws {
        URLProtocol.registerClass(Server.self)
        Lag.start()
        NSLog("TIMES test \(name)")
    }

    override func tearDown() async throws {
        URLProtocol.unregisterClass(Server.self)
    }

    /// iOS 26 stops a photo in a list before anybody sees it. Then it has failed, and `AsyncImage` leaves it so.
    func testStoppedPhotoLoadsAgain() throws {
        try each { view, name in
            let shown = try failed(.cancelled) { UIHostingController(rootView: view) }
            XCTAssertTrue(OldShown.waits(5) { Server.asked == 2 }, "\(name): asked \(Server.asked) times")
            OldShown.wait(0.5)
            XCTAssertEqual(Server.asked, 2, "\(name): what is there is not asked for again")
            shown.close()
        }
    }

    func testFailedPhotoLoadsAgainWhenThePageComesBack() throws {
        try each { view, name in
            let shown = try failed(.timedOut) { UINavigationController(rootViewController: UIHostingController(rootView: view)) }
            let pages = try XCTUnwrap(shown.window.rootViewController as? UINavigationController)
            OldShown.wait(0.5)
            XCTAssertEqual(Server.asked, 1, "\(name): as long as it is seen, it does not ask by itself")
            pages.pushViewController(UIViewController(), animated: false)
            OldShown.wait(0.5)
            pages.popViewController(animated: false)
            XCTAssertTrue(OldShown.waits(5) { Server.asked == 2 }, "\(name): asked \(Server.asked) times")
            OldShown.wait(0.5)
            XCTAssertEqual(Server.asked, 2, "\(name): once is enough")
            shown.close()
        }
    }

    /// iOS alone, the same way. Once this fails, `ImageLoadedAgain` has nothing to do for a photo that was stopped.
    func testStoppedPhotoOfIOSStaysAway() throws {
        let shown = try failed(.cancelled) { UIHostingController(rootView: AsyncImage(url: url).asksServer()) }
        Shown.wait(1)
        XCTAssertEqual(Server.asked, 1)
        shown.close()
    }

    /// The page once its photo has failed. About once in 250 times iOS 27.3 does not pass on what `Server` answers, and the photo
    /// goes on loading. That says nothing about one that failed, so the page is opened again.
    private func failed(_ code: URLError.Code, _ page: () -> UIViewController) throws -> Shown {
        for _ in 0..<3 {
            NSLog("TIMES opens")
            Server.fail(with: code)
            let shown = try Shown(page: page())
            if OldShown.waits(5, until: { Server.hasAnswered }) { return shown }
            NSLog("TIMES no answer, closes")
            shown.close()
            NSLog("TIMES closed")
        }
        throw URLError(.cannotConnectToHost)
    }

    private func each(_ check: (AnyView, String) throws -> Void) rethrows {
        try check(AnyView(Avatar(.url(url, name: "林怡君")).asksServer()), "Avatar")
        try check(AnyView(Photo("觀星營", url: url, aspectRatio: 1).asksServer()), "Photo")
    }
}

private extension View {
    /// Since iOS 27 `AsyncImage` has a session of its own, "with a default URLSessionConfiguration", and only the shared one
    /// asks a class that is registered: https://developer.apple.com/documentation/swiftui/asyncimage
    @ViewBuilder
    func asksServer() -> some View {
        if #available(iOS 27, *) { asyncImageURLSession(Server.session) } else { self }
    }
}

/// Fails once, and has the picture from then on.
private final class Server: URLProtocol {
    private struct State {
        var asked = 0
        var hasAnswered = false
        var failure = URLError.Code.cancelled
    }

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Server.self]
        return URLSession(configuration: configuration)
    }()
    private static let state = OSAllocatedUnfairLock(initialState: State())
    /// One blue point.
    private static let picture = Data(
        base64Encoded: """
            iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMw\
            aPgPAAKTAbCN+Ty9AAAAAElFTkSuQmCC
            """
    )

    static var asked: Int { state.withLock { $0.asked } }
    /// The answer has reached the one who asked.
    static var hasAnswered: Bool { state.withLock { $0.hasAnswered } }

    static func fail(with code: URLError.Code) {
        state.withLock { $0 = State(failure: code) }
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "photos.example" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let failure: URLError.Code? = Self.state.withLock { state in
            state.asked += 1
            return state.asked == 1 ? state.failure : nil
        }
        NSLog("TIMES asks \(task?.taskIdentifier ?? -1) fails: \(failure != nil)")
        if let failure {
            client?.urlProtocol(self, didFailWithError: URLError(failure))
        } else if let url = request.url, let picture = Self.picture,
                  let answer = HTTPURLResponse(
                      url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "image/png"]
                  ) {
            client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: picture)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {
        NSLog("TIMES stops \(task?.taskIdentifier ?? -1)")
        Self.state.withLock { $0.hasAnswered = true }
    }
}

/// How long the main thread stood still.
private enum Lag {
    nonisolated(unsafe) private static var isOn = false

    static func start() {
        guard !isOn else { return }
        isOn = true
        Thread.detachNewThread {
            while true {
                let asked = Date.now
                let done = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { done.signal() }
                done.wait()
                let main = Date.now.timeIntervalSince(asked)
                let second = Date.now
                DispatchQueue.global(qos: .utility).async { done.signal() }
                done.wait()
                let other = Date.now.timeIntervalSince(second)
                if main > 0.4 || other > 0.4 { NSLog("TIMES stood still: main \(main), others \(other)") }
                Thread.sleep(forTimeInterval: 0.1)
            }
        }
    }
}

@MainActor
private enum OldShown {
    static func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: .now + seconds) }

    static func waits(_ seconds: TimeInterval, until isSo: () -> Bool) -> Bool {
        let end = Date.now + seconds
        while !isSo(), Date.now < end { wait(0.05) }
        return isSo()
    }
}
