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
            XCTAssertTrue(Shown.waits { Server.asked(for: url) == 2 }, "\(name): asked \(Server.asked(for: url)) times")
            Shown.wait(0.5)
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
            XCTAssertTrue(Shown.waits { Server.asked(for: url) == 2 }, "\(name): asked \(Server.asked(for: url)) times")
            Shown.wait(0.5)
            XCTAssertEqual(Server.asked(for: url), 2, "\(name): once is enough")
            shown.close()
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

/// Fails once for each picture, and has it from then on. Each has an address of its own, so that what an earlier page still asks for
/// does not count for the next one.
private final class Server: URLProtocol {
    private struct State {
        let failure: URLError.Code
        var asked = 0
        var hasAnswered = false
    }

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Server.self]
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

    static func newPicture(failsWith failure: URLError.Code) -> URL? {
        let url = URL(string: "https://photos.example/\(UUID().uuidString).png")
        if let url { states.withLock { $0[url] = State(failure: failure) } }
        return url
    }

    static func asked(for url: URL?) -> Int { states.withLock { states in url.flatMap { states[$0]?.asked } ?? 0 } }
    /// The answer has reached the one who asked.
    static func hasAnswered(for url: URL?) -> Bool { states.withLock { states in url.flatMap { states[$0]?.hasAnswered } ?? false } }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "photos.example" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let failure: URLError.Code? = Self.states.withLock { states in
            guard let url = request.url, let state = states[url] else { return nil }
            states[url]?.asked += 1
            return state.asked == 0 ? state.failure : nil
        }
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
        Self.states.withLock { states in
            if let url = request.url { states[url]?.hasAnswered = true }
        }
    }
}
