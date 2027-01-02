import AppDesignSystem
import SwiftUI
import Synchronization

/// The page of `testFailedPhotoLoadsAgainWhenItComesBack`: photos on a server that the phone reaches only
/// later, `AsyncImage` alone beside them, a photo that never answers, and one whose file is gone.
struct LatePhotos: View {
    /// Every opened page has its own server, and is offline at first.
    @State private var host = UUID().uuidString.lowercased() + ".example.com"

    private var url: URL? { URL(string: "https://\(host)/poster.png") }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack {
                    Photo("東館的工具牆", url: url, aspectRatio: 1).frame(width: 64)
                    AttachmentThumbnail("工作坊的海報", open: {}) {
                        Photo(nil, url: url, aspectRatio: 1)
                    }
                    AsyncImage(url: url) { phase in
                        Text(verbatim: phase.error == nil ? "iOS alone: loads" : "iOS alone: failed")
                    }
                    Photo("等不到的照片", url: LateServer.neverThere, aspectRatio: 1)
                        .frame(width: 64)
                    Photo("刪掉的照片", url: .temporaryDirectory.appending(path: "gone.png"), aspectRatio: 1)
                        .frame(width: 64)
                    ForEach(Painting.allCases) { Photo($0.description, url: $0.file(), aspectRatio: 1) }
                }
            }
            .navigationTitle("工作坊")
            .toolbar {
                Button("連上網路", systemImage: "wifi") {
                    let picture = Painting.workshop.file()
                    LateServer.pictures.withLock { $0[host] = picture }
                }
                NavigationLink("下一頁") { Text("下一頁的內容") }
            }
        }
        .loading(with: LateServer.session)
    }
}

extension View {
    @ViewBuilder
    func loading(with session: URLSession) -> some View {
        if #available(iOS 27, *) {
            asyncImageURLSession(session)
        } else {
            self
        }
    }
}

/// Says that there is no network until somebody puts a picture on it.
final class LateServer: URLProtocol {
    private static let silent = "silent.example.com"
    static let neverThere = URL(string: "https://\(silent)/studio.png")
    static let pictures = Mutex<[String: URL]>([:])
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [LateServer.self]
        // What never answers is still loading after a minute too.
        configuration.timeoutIntervalForRequest = 3600
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { request.url?.scheme == "https" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host(), host != Self.silent else { return }
        guard
            let file = Self.pictures.withLock({ $0[host] }), let picture = try? Data(contentsOf: file),
            let answer = HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "image/png"]
            )
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: picture)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
