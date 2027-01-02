import SwiftUI

/// In which order a list stands, as people choose it in 更多: Menu.spec.md 「排序」.
struct RowOrder<Key: Hashable & CaseIterable & RawRepresentable> where Key.RawValue == String {
    private(set) var key: Key
    private(set) var isAscending = true

    init(_ key: Key) { self.key = key }

    /// The same one again turns the order round.
    mutating func choose(_ new: Key) {
        isAscending = key == new ? !isAscending : true
        key = new
    }

    func turned<Item>(_ ascending: [Item]) -> [Item] { isAscending ? ascending : ascending.reversed() }
}

/// The choices for it, as in Files: files-menu.
struct RowOrderMenu<Key: Hashable & CaseIterable & RawRepresentable>: View where Key.RawValue == String {
    @Binding var order: RowOrder<Key>

    var body: some View {
        ForEach(Array(Key.allCases), id: \.self) { one in
            Toggle(isOn: Binding { order.key == one } set: { _ in order.choose(one) }) {
                Text(one.rawValue)
                if order.key == one { Text(order.isAscending ? "升冪排序" : "降冪排序") }
            }
        }
    }
}
