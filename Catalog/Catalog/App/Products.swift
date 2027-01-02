import AppDesignSystem
import SwiftUI

/// The products made with the library. The name is what the UI tests ask for.
@MainActor
enum Products {
    static let all: [(name: String, title: String)] = [
        ("equipment-loan", "器材借用"),
    ]

    static func view(_ name: String) -> AnyView? {
        switch name {
        case "equipment-loan": AnyView(EquipmentLoanApp())
        case let name where name.hasPrefix("drag/"): AnyView(DragPage(String(name.dropFirst(5))))
        default: nil
        }
    }
}
