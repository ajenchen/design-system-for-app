import SwiftUI

extension EnvironmentValues {
    /// The moment that the components take for now when they say 「今天」 or count days. Only previews and tests set it,
    /// so that a picture looks the same tomorrow.
    public var today: Date {
        get { givenToday ?? Clock.shared.now }
        set { givenToday = newValue }
    }

    @Entry private var givenToday: Date? = nil
}

/// The time. Every view that reads it is drawn again when iOS says that a new day has begun, also while the app slept.
private final class Clock: Observable, Sendable {
    static let shared = Clock()

    private let registrar = ObservationRegistrar()

    var now: Date {
        registrar.access(self, keyPath: \.now)
        return .now
    }

    private init() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main
        ) { _ in
            self.registrar.withMutation(of: self, keyPath: \.now) {}
        }
    }
}
