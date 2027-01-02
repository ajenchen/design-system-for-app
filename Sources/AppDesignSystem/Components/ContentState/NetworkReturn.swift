import Network
import SwiftUI

public extension View {
    /// Loads once when the network is back, for a page that keeps its old content and says 離線 below its title.
    /// `contentState` and `ContentStateRow` do it themselves.
    ///
    /// - Parameters:
    ///   - isOffline: Whether loading failed because there is no network. If the network was there all the time, that
    ///     was not the reason, and nothing happens.
    ///   - load: Goes on when this view goes away.
    func onNetworkReturn(isOffline: Bool, load: @escaping @MainActor () async -> Void) -> some View {
        modifier(NetworkReturn(isOffline: isOffline, load: load))
    }
}

extension Error {
    /// Whether loading failed because there is no network, or none that this app may use now: "an internet connection
    /// hasn’t been established and can’t be established automatically"
    /// (https://developer.apple.com/documentation/foundation/urlerror/notconnectedtointernet), and the same where the
    /// cellular network allows none, abroad and during a call. iOS has another error for one that went away while it
    /// loaded, and Apple has that tried again after "a reachability query" too:
    /// https://developer.apple.com/library/archive/qa/qa1941/_index.html
    var isOffline: Bool {
        switch (self as? URLError)?.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .callIsActive: true
        default: false
        }
    }
}

/// "When the host becomes reachable again, your app should retry the connection attempt automatically without user
/// intervention": Networking Overview.
private struct NetworkReturn: ViewModifier {
    let isOffline: Bool
    let load: @MainActor () async -> Void
    /// Kept while another page lies over this one: the task ends then, and the network can come back meanwhile.
    @State private var wasAway = false

    func body(content: Content) -> some View {
        content.task(id: isOffline) {
            guard isOffline else {
                wasAway = false
                return
            }
            for await path in NWPathMonitor() {
                if path.status != .satisfied {
                    wasAway = true
                } else if wasAway {
                    wasAway = false
                    // On its own, because `load` changes `isOffline`, and that ends this task.
                    Task { await load() }
                }
            }
        }
    }
}
