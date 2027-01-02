@testable import AppDesignSystem
import os
import SwiftUI
import XCTest

/// A photo that could not be loaded is asked for again, without anybody doing something.
@MainActor
final class PhotoTests: XCTestCase {
    override func setUp() async throws {
        URLProtocol.registerClass(Server.self)
    }

    override func tearDown() async throws {
        URLProtocol.unregisterClass(Server.self)
    }

    /// iOS 26 stops a photo in a list before anybody sees it. Then it has failed, and `AsyncImage` leaves it so.
    func testStoppedPhotoLoadsAgain() throws {
        try each { view, name in
            let url = Server.newPicture(failsWith: .cancelled)
            let shown = try Shown(view(url).asksServer())
            XCTAssertTrue(Shown.waits { Server.asked(for: url) >= 2 }, "\(name): asked \(Server.asked(for: url)) times")
            Shown.wait(1.5)
            XCTAssertEqual(Server.asked(for: url), 2, "\(name): what is there is not asked for again")
            shown.close()
        }
    }

    func testFailedPhotoLoadsAgainWhenThePageComesBack() throws {
        try each { view, name in
            let url = Server.newPicture(failsWith: .timedOut)
            let pages = UINavigationController(rootViewController: UIHostingController(rootView: view(url).asksServer()))
            let shown = try Shown(page: pages)
            XCTAssertTrue(Shown.waits { Server.hasAnswered(for: url) }, name)
            Shown.wait(0.5)
            XCTAssertEqual(Server.asked(for: url), 1, "\(name): as long as it is seen, it does not ask by itself")
            pages.pushViewController(UIViewController(), animated: false)
            Shown.wait(0.5)
            pages.popViewController(animated: false)
            XCTAssertTrue(Shown.waits { Server.asked(for: url) >= 2 }, "\(name): asked \(Server.asked(for: url)) times")
            // Longer than the answer takes, so that nobody asks again meanwhile either.
            Shown.wait(1.5)
            XCTAssertEqual(Server.asked(for: url), 2, "\(name): once is enough")
            shown.close()
        }
    }

    /// One that never comes is not asked for again and again.
    func testPhotoThatNeverComesIsLeftAlone() throws {
        let failures: [(URLError.Code, Int)] = [(.cancelled, 2), (.timedOut, 1)]
        for (failure, times) in failures {
            try each { view, name in
                let url = Server.newPicture(failsWith: failure, times: .max)
                let pages = UINavigationController(rootViewController: UIHostingController(rootView: view(url).asksServer()))
                let shown = try Shown(page: pages)
                XCTAssertTrue(Shown.waits { Server.asked(for: url) >= times }, "\(name): asked \(Server.asked(for: url)) times")
                Shown.wait(1.5)
                XCTAssertEqual(Server.asked(for: url), times, "\(name), \(failure): while it is seen")
                pages.pushViewController(UIViewController(), animated: false)
                Shown.wait(0.5)
                pages.popViewController(animated: false)
                XCTAssertTrue(Shown.waits { Server.asked(for: url) > times }, "\(name): asked \(Server.asked(for: url)) times")
                Shown.wait(1.5)
                XCTAssertEqual(Server.asked(for: url), times + 1, "\(name), \(failure): when its page is back")
                shown.close()
            }
        }
    }

    /// iOS alone, the same way. Once this fails, `ImageLoadedAgain` has nothing to do for a photo that was stopped.
    func testStoppedPhotoOfIOSStaysAway() throws {
        let url = Server.newPicture(failsWith: .cancelled)
        let shown = try Shown(AsyncImage(url: url).asksServer())
        XCTAssertTrue(Shown.waits { Server.hasAnswered(for: url) })
        Shown.wait(1)
        XCTAssertEqual(Server.asked(for: url), 1)
        shown.close()
    }

    private func each(_ check: ((URL?) -> AnyView, String) throws -> Void) rethrows {
        try check({ AnyView(Avatar(.url($0, name: "林怡君"))) }, "Avatar")
        try check({ AnyView(Photo("觀星營", url: $0, aspectRatio: 1)) }, "Photo")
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

/// Fails at once the first time, and has the picture from then on, after a second. Each picture has an address of its own, so that
/// what an earlier page still asks for does not count for the next one.
private final class Server: URLProtocol {
    private struct State {
        let failure: URLError.Code
        let failures: Int
        var asked = 0
        var hasAnswered = false
    }

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Server.self]
        // So that only this server says that it failed.
        configuration.timeoutIntervalForRequest = 3600
        return URLSession(configuration: configuration)
    }()
    private static let states = OSAllocatedUnfairLock(initialState: [URL: State]())
    /// One blue point.
    private static let picture = Data(
        base64Encoded: """
            iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMw\
            aPgPAAKTAbCN+Ty9AAAAAElFTkSuQmCC
            """
    )

    static func newPicture(failsWith failure: URLError.Code, times failures: Int = 1) -> URL? {
        let url = URL(string: "https://photos.example/\(UUID().uuidString).png")
        if let url { states.withLock { $0[url] = State(failure: failure, failures: failures) } }
        return url
    }

    static func asked(for url: URL?) -> Int { state(of: url)?.asked ?? 0 }
    /// The answer has reached the one who asked.
    static func hasAnswered(for url: URL?) -> Bool { state(of: url)?.hasAnswered ?? false }

    private static func state(of url: URL?) -> State? {
        guard let url else { return nil }
        return states.withLock { $0[url] }
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "photos.example" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let failure: URLError.Code? = Self.states.withLock { states in
            states[url]?.asked += 1
            return states[url].flatMap { $0.asked <= $0.failures ? $0.failure : nil }
        }
        if let failure {
            client?.urlProtocol(self, didFailWithError: URLError(failure))
        } else {
            let modes: [RunLoop.Mode] = [.default, RunLoop.current.currentMode ?? .default]
            perform(#selector(sendPicture), with: nil, afterDelay: 1, inModes: modes)
        }
    }

    @objc private func sendPicture() {
        guard let url = request.url, let picture = Self.picture,
              let answer = HTTPURLResponse(
                  url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "image/png"]
              )
        else { return }
        client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: picture)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
        NSObject.cancelPreviousPerformRequests(withTarget: self)
        guard let url = request.url else { return }
        Self.states.withLock { $0[url]?.hasAnswered = true }
    }
}
