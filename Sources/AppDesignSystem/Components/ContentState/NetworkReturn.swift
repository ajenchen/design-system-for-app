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
    /// Whether loading failed because there is no network, or none that this app may use now.
    var isOffline: Bool {
        switch (self as? URLError)?.code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .callIsActive: true
        default: false
        }
    }

    /// Whether it can work once the network is back. One that went away in the middle has an error of its own: "If a connection
    /// is established and then drops, the completion handler or delegate receives an error, such as
    /// NSURLErrorNetworkConnectionLost",
    /// https://developer.apple.com/documentation/foundation/urlsessionconfiguration/waitsforconnectivity. A server that hangs up
    /// has the same one, so no page says for it that there is no network.
    var waitsForNetwork: Bool { isOffline || (self as? URLError)?.code == .networkConnectionLost }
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
