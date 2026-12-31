import AppDesignSystem
import SwiftUI

// All text of the examples lives in this one file. It is made up for this catalog: a community centre that lends out
// equipment. Never copy names, wording or data from a real product, a customer or a private design file.

struct Place: Identifiable, Hashable {
    let id: String
    let name: String
    let hours: String
}

enum LoanStatus: String, CaseIterable, Identifiable, Hashable {
    case available = "可借用"
    case onLoan = "借出中"
    case repair = "維修中"

    var id: String { rawValue }

    var hue: Hue {
        switch self {
        case .available: .green
        case .onLoan: .blue
        case .repair: .orange
        }
    }

    @MainActor var tag: Tag { Tag(rawValue, hue: hue) }

    var example: String {
        switch self {
        case .available: "三腳架"
        case .onLoan: "投影機"
        case .repair: "充電電鑽"
        }
    }
}

struct Equipment: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let hue: Hue
    let place: Place
    let longestLoan: Int
    var status: LoanStatus
    var startDate: Date?
    var dueDate: Date?
    var purpose = ""
}

struct Person: Identifiable, Hashable {
    let id: String
    let name: String
    let team: String

    var face: Image? { SampleData.face(name) }

    /// The way the components of the library take a person.
    var item: PersonItem { PersonItem(id: id, name: name, subtitle: team, image: face) }
}

enum SampleData {
    /// The day the examples take place, so that a recording made tomorrow shows the same dates.
    static let today = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 3, day: 8, hour: 9))!

    static let places = [
        Place(id: "east", name: "東館櫃台", hours: "9:00–18:00"),
        Place(id: "west", name: "西館櫃台", hours: "9:00–18:00"),
        Place(id: "library", name: "圖書室", hours: "10:00–21:00"),
        Place(id: "studio", name: "攝影棚", hours: "13:00–21:00"),
        Place(id: "workshop", name: "木工坊", hours: "13:00–17:00"),
        Place(id: "garden", name: "屋頂菜園", hours: "7:00–11:00"),
        Place(id: "hall", name: "活動中心", hours: "9:00–22:00"),
    ]

    static let equipment = [
        item("tripod", "三腳架", "camera.aperture", .indigo, "studio", 7, .available),
        item("lantern", "露營燈", "lamp.table", .amber, "east", 14, .available),
        item("projector", "投影機", "videoprojector", .purple, "hall", 3, .onLoan),
        item("microphone", "無線麥克風", "music.microphone", .magenta, "hall", 3, .available),
        item("drill", "充電電鑽", "wrench.and.screwdriver", .deepOrange, "workshop", 5, .repair),
        item("light", "補光燈", "lightbulb", .yellow, "studio", 7, .available),
        item("telescope", "天文望遠鏡", "binoculars", .blue, "library", 5, .available),
        item("trowel", "園藝工具組", "leaf", .green, "garden", 14, .available),
    ]

    static let people = [
        Person(id: "he", name: "許家禾", team: "週末木工班"),
        Person(id: "cheng", name: "林以澄", team: "星空觀察社"),
        Person(id: "mu", name: "葉沐恩", team: "屋頂菜園"),
    ]

    /// Who has which face. The numbers are the pictures in `Assets.xcassets/People`, and no two people have the same.
    private static let faces = [
        "許家禾": 54,
        "林以澄": 32,
        "葉沐恩": 59,
        "唐語宸": 69,
        "石承翰": 60,
        "方雅雲": 25,
        "江季恩": 52,
        "鍾柏宇": 17,
        "蕭若嵐": 23,
        "溫予暖": 49,
        "柯宜庭": 5,
        "游子晴": 26,
        "瑪克西米利安娜．費瑟斯通豪－康斯坦丁諾普魯": 44,
        "Alexandria Montgomery-Featherstonehaugh": 21,
        "張哲宇": 11,
        "余品妍": 36,
        "魏廷安": 14,
        "莫庭瑋": 12,
        "藍怡娜": 30,
        "施佩君": 48,
        "白書瑜": 68,
        "高凱傑": 51,
    ]

    /// The picture of the person with this name.
    static func face(_ name: String) -> Image? { faces[name].map { Image("People/face-\($0)") } }

    static let topics = [
        "天文", "園藝", "木工", "照明", "急救", "露營", "烘焙", "健行", "潛水", "攝影", "音樂", "手作",
    ]

    private static func item(
        _ id: String, _ name: String, _ symbol: String, _ hue: Hue, _ place: String, _ days: Int, _ status: LoanStatus
    ) -> Equipment {
        Equipment(
            id: id, name: name, symbol: symbol, hue: hue, place: places.first { $0.id == place }!,
            longestLoan: days, status: status,
            startDate: status == .onLoan ? Calendar.current.date(byAdding: .day, value: -1, to: today) : nil,
            dueDate: status == .onLoan ? Calendar.current.date(byAdding: .day, value: 2, to: today) : nil
        )
    }
}

extension SampleData {
    /// The day some days after the day the examples take place, such as 2027/3/14. `.long` on the page of one thing.
    static func day(_ days: Int, _ form: Date.FormatStyle.DateStyle = .numeric) -> String {
        (Calendar.current.date(byAdding: .day, value: days, to: today) ?? today).dayText(form, today: today)
    }
}
