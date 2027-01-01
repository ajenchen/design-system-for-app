import SwiftUI

extension EnvironmentValues {
    /// The moment that the components take for now when they say 「今天」 or count days. Only previews and tests set it,
    /// so that a picture looks the same tomorrow.
    @Entry public var today: Date = .now
}
