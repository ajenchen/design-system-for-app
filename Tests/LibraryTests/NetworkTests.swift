@testable import AppDesignSystem
import XCTest

/// What a failure says about the network.
final class NetworkTests: XCTestCase {
    private let offline: [URLError.Code] = [.notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .callIsActive]
    private let other: [URLError.Code] = [.timedOut, .cannotConnectToHost, .cannotFindHost, .badServerResponse, .cancelled]

    func testWhatWaitsForTheNetwork() {
        for code in offline + [.networkConnectionLost] { XCTAssertTrue(URLError(code).waitsForNetwork, "\(code)") }
        for code in other { XCTAssertFalse(URLError(code).waitsForNetwork, "\(code)") }
        XCTAssertFalse(CocoaError(.fileNoSuchFile).waitsForNetwork)
    }

    /// A server can hang up while the network is there.
    func testOnlyWithoutNetworkAPageSaysSo() {
        for code in offline { XCTAssertTrue(URLError(code).isOffline, "\(code)") }
        for code in other + [.networkConnectionLost] { XCTAssertFalse(URLError(code).isOffline, "\(code)") }
    }
}
