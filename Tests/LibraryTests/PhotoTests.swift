@testable import AppDesignSystem
import os
import SwiftUI
import XCTest

/// A photo that could not be loaded is asked for again, without anybody doing something.
@MainActor
final class PhotoTests: XCTestCase {
    private let url = URL(string: "https://photos.example/person.png")

    override func setUp() async throws {
        URLProtocol.registerClass(Server.self)
    }

    override func tearDown() async throws {
        URLProtocol.unregisterClass(Server.self)
    }

    /// iOS 26 stops a photo in a list before anybody sees it. Then it has failed, and `AsyncImage` leaves it so.
    func testStoppedPhotoLoadsAgain() throws {
        try each { view, name in
            Server.fail(with: .cancelled)
            let shown = try Shown(view)
            XCTAssertTrue(Shown.waits { Server.asked == 2 }, "\(name): asked \(Server.asked) times")
            Shown.wait(0.5)
            XCTAssertEqual(Server.asked, 2, "\(name): what is there is not asked for again")
            shown.close()
        }
    }

    func testFailedPhotoLoadsAgainWhenThePageComesBack() throws {
        try each { view, name in
            Server.fail(with: .timedOut)
            let pages = UINavigationController(rootViewController: UIHostingController(rootView: view))
            let shown = try Shown(page: pages)
            XCTAssertTrue(Shown.waits { Server.asked == 1 }, name)
            Shown.wait(0.5)
            XCTAssertEqual(Server.asked, 1, "\(name): as long as it is seen, it does not ask by itself")
            pages.pushViewController(UIViewController(), animated: false)
            Shown.wait(0.5)
            pages.popViewController(animated: false)
            XCTAssertTrue(Shown.waits { Server.asked == 2 }, "\(name): asked \(Server.asked) times")
            shown.close()
        }
    }

    /// iOS alone, the same way. Once this fails, `ImageLoadedAgain` has nothing to do for a photo that was stopped.
    func testStoppedPhotoOfIOSStaysAway() throws {
        Server.fail(with: .cancelled)
        let shown = try Shown(AsyncImage(url: url).asksServer())
        XCTAssertTrue(Shown.waits { Server.asked == 1 })
        Shown.wait(1)
        XCTAssertEqual(Server.asked, 1)
        shown.close()
    }

    /// Trial: what iOS alone makes of each failure, while it is seen and when the page comes back.
    func testTrialPhotoOfIOS() throws {
        for code in [URLError.Code.cancelled, .timedOut, .notConnectedToInternet, .networkConnectionLost] {
            Server.fail(with: code)
            let said = OSAllocatedUnfairLock(initialState: [String]())
            let photo = AsyncImage(url: url) { phase in
                let word = Self.word(phase)
                Text(word).onChange(of: word, initial: true) { said.withLock { $0.append(word) } }
            }
            let pages = UINavigationController(rootViewController: UIHostingController(rootView: photo.asksServer()))
            let shown = try Shown(page: pages)
            defer { shown.close() }
            Shown.wait(1.5)
            print("WAYS photo of iOS \(code.rawValue): asked \(Server.asked), \(said.withLock { $0 })")
            pages.pushViewController(UIViewController(), animated: false)
            Shown.wait(0.5)
            pages.popViewController(animated: false)
            Shown.wait(1.5)
            print("WAYS photo of iOS \(code.rawValue), back: asked \(Server.asked), \(said.withLock { $0 })")
        }
    }

    private static func word(_ phase: AsyncImagePhase) -> String {
        switch phase {
        case .empty: "empty"
        case .success: "there"
        case .failure(let error): "failed \((error as? URLError)?.code.rawValue ?? 0)"
        @unknown default: "new"
        }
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

    override func stopLoading() {}
}
