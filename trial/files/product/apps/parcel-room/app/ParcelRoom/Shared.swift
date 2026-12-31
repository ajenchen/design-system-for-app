import AppDesignSystem
import Foundation

/// parcel-room.json.
struct Shared: Decodable {
    struct Flat: Decodable { let name: String; let phoneTail: String }
    struct State: Decodable, Identifiable { let id: String; let label: String; let hue: String? }
    struct Rules: Decodable { let overdueDays: Int; let open: String; let close: String }
    struct Patterns: Decodable { let trackingNo: String; let shelf: String; let phoneTail: String; let largeShelfPrefix: String }
    struct Words: Decodable {
        let unknownFlat, noCarrier, badTrackingNo, badShelf, largeShelf, large: String
        let badTail, wrongTail, tailHint, noteHidden, noteExample, noPhoto, remindOnce: String
        let registered, noteSaved, reminded, collected: String
    }
    struct Seed: Decodable {
        let n: Int
        let flat, carrier, shelf, trackingNo, status, note: String
        let daysAgo, hour, minute: Int
        let remindedDaysAgo, remindedHour, remindedMinute: Int?
    }

    let flats: [String: Flat]
    let me: String
    let carriers: [String]
    let states: [State]
    let rules: Rules
    let noteLimit: Int
    let patterns: Patterns
    let words: Words
    let parcels: [Seed]

    static let data: Shared = {
        guard let url = Bundle.main.url(forResource: "parcel-room", withExtension: "json"),
              let bytes = try? Data(contentsOf: url),
              let value = try? JSONDecoder().decode(Shared.self, from: bytes)
        else { fatalError("parcel-room.json is missing or does not fit Shared") }
        return value
    }()

    func state(_ id: String) -> State { states.first { $0.id == id } ?? states[0] }
}
