import AppDesignSystem
import Foundation

struct Workshop: Identifiable {
    enum Status {
        case open, registered, full

        var title: LocalizedStringResource {
            switch self {
            case .open: "可報名"
            case .registered: "已報名"
            case .full: "額滿"
            }
        }

        var hue: Hue {
            switch self {
            case .open: .green
            case .registered: .blue
            case .full: .orange
            }
        }
    }

    let id: Int
    let title: String
    let symbol: String
    let hue: Hue
    let teacher: String
    let start: Date
    let place: String
    var status: Status

    /// iOS writes the date the way the language and the region of the phone want it.
    var time: String { start.formatted(.dateTime.year().month().day().weekday().hour().minute()) }

    static let examples = [
        Workshop(
            id: 1, title: "木作入門", symbol: "hammer", hue: .orange, teacher: "許家禾",
            start: march(13, hour: 14), place: "木工坊", status: .open
        ),
        Workshop(
            id: 2, title: "修理腳踏車", symbol: "bicycle", hue: .indigo, teacher: "周明澤",
            start: march(14, hour: 10), place: "東館", status: .open
        ),
        Workshop(
            id: 3, title: "屋頂種菜", symbol: "leaf", hue: .green, teacher: "葉書妤",
            start: march(20, hour: 8), place: "屋頂菜園", status: .full
        ),
    ]

    private static func march(_ day: Int, hour: Int) -> Date {
        let parts = DateComponents(year: 2027, month: 3, day: day, hour: hour)
        return Calendar(identifier: .gregorian).date(from: parts) ?? .distantFuture
    }
}
