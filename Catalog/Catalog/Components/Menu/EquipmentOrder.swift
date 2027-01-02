/// In which order the equipment stands.
enum EquipmentOrder: String, CaseIterable {
    case name = "名稱"
    case place = "取件地點"
    case days = "最長天數"

    func isInOrder(_ first: Equipment, _ second: Equipment) -> Bool {
        switch self {
        case .name: first.name.localizedStandardCompare(second.name) == .orderedAscending
        case .place: first.place.name.localizedStandardCompare(second.place.name) == .orderedAscending
        case .days: first.longestLoan < second.longestLoan
        }
    }
}

extension RowOrder<EquipmentOrder> {
    var equipment: [Equipment] { turned(SampleData.equipment.sorted(by: key.isInOrder)) }
}
