@testable import AppDesignSystem
import XCTest

/// Which failures wait for the network.
final class NetworkTests: XCTestCase {
    func testWhatWaitsForTheNetwork() {
        let waits: [URLError.Code] = [
            .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .callIsActive,
        ]
        for code in waits { XCTAssertTrue(URLError(code).isOffline, "\(code)") }
        for code in [URLError.Code.timedOut, .cannotConnectToHost, .badServerResponse, .cancelled, .cannotFindHost] {
            XCTAssertFalse(URLError(code).isOffline, "\(code)")
        }
        XCTAssertFalse(CocoaError(.fileNoSuchFile).isOffline)
    }
}
