import SwiftUI

/// In which order the equipment stands, and the choices for it in 更多, as in Files: files-menu.
struct EquipmentOrder {
    enum Key: String, CaseIterable, Identifiable {
        case name = "名稱"
        case place = "取件地點"
        case days = "最長天數"

        var id: String { rawValue }

        func isInOrder(_ first: Equipment, _ second: Equipment) -> Bool {
            switch self {
            case .name: first.name.localizedStandardCompare(second.name) == .orderedAscending
            case .place: first.place.name.localizedStandardCompare(second.place.name) == .orderedAscending
            case .days: first.longestLoan < second.longestLoan
            }
        }
    }

    private(set) var key = Key.name
    private(set) var isAscending = true

    var items: [Equipment] {
        let ascending = SampleData.equipment.sorted(by: key.isInOrder)
        return isAscending ? ascending : ascending.reversed()
    }

    /// The same one again turns the order round.
    mutating func choose(_ new: Key) {
        isAscending = key == new ? !isAscending : true
        key = new
    }
}

struct EquipmentOrderMenu: View {
    @Binding var order: EquipmentOrder

    var body: some View {
        ForEach(EquipmentOrder.Key.allCases) { one in
            Toggle(isOn: Binding { order.key == one } set: { _ in order.choose(one) }) {
                Text(one.rawValue)
                if order.key == one { Text(order.isAscending ? "升冪排序" : "降冪排序") }
            }
        }
    }
}
