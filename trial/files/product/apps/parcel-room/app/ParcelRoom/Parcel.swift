import AppDesignSystem
import Foundation
import Observation

enum Role: String, CaseIterable, Identifiable {
    case resident, desk, admin

    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .resident: "住戶"
        case .desk: "櫃台"
        case .admin: "管理員"
        }
    }
}

struct Parcel: Identifiable {
    struct Entry: Identifiable {
        let id = UUID()
        let date: Date
        let text: String
    }

    let id: String
    let trackingNo: String
    let flat: String
    let carrier: String
    let arrived: Date
    let shelf: String
    let isLarge: Bool
    var status: String
    var lastReminded: Date?
    var note: String
    var history: [Entry]

    var resident: String { Shared.data.flats[flat]?.name ?? "" }
    var name: String { "\(flat) \(resident)" }

    /// Overdue goes before notified.
    var state: Shared.State {
        let shared = Shared.data
        guard status == "waiting" else { return shared.state(status) }
        if Date.now.timeIntervalSince(arrived) > Double(shared.rules.overdueDays) * 86_400 { return shared.state("overdue") }
        return shared.state(lastReminded == nil ? "waiting" : "notified")
    }

    var canRemind: Bool {
        status == "waiting" && !(lastReminded.map { Calendar.current.isDateInToday($0) } ?? false)
    }

    @MainActor var tag: Tag { Tag(state.label, hue: state.hue.flatMap(Hue.init(rawValue:))) }
}

/// The parcels, only in memory.
@MainActor @Observable
final class ParcelStore {
    private(set) var parcels: [Parcel] = Shared.data.parcels.map { ParcelStore.seeded($0) }

    func visible(to role: Role) -> [Parcel] {
        parcels.filter { role != .resident || $0.flat == Shared.data.me }.sorted { $0.arrived > $1.arrived }
    }

    func register(flat: String, carrier: String, trackingNo: String, shelf: String, isLarge: Bool) {
        let now = Date.now
        parcels.append(Parcel(
            id: Self.identifier(parcels.count + 1), trackingNo: trackingNo, flat: flat, carrier: carrier, arrived: now,
            shelf: shelf, isLarge: isLarge, status: "waiting", lastReminded: nil, note: "",
            history: [.init(date: now, text: Self.registered(shelf))]
        ))
    }

    func collect(_ id: Parcel.ID) {
        change(id, Shared.data.words.collected) { $0.status = "collected" }
    }

    func remind(_ ids: Set<Parcel.ID>) {
        for parcel in parcels where ids.contains(parcel.id) && parcel.canRemind {
            change(parcel.id, Shared.data.words.reminded) { $0.lastReminded = .now }
        }
    }

    func save(note: String, of id: Parcel.ID) {
        guard parcels.contains(where: { $0.id == id && $0.note != note }) else { return }
        change(id, Shared.data.words.noteSaved) { $0.note = note }
    }

    private func change(_ id: Parcel.ID, _ entry: String, _ edit: (inout Parcel) -> Void) {
        guard let index = parcels.firstIndex(where: { $0.id == id }) else { return }
        edit(&parcels[index])
        parcels[index].history.append(.init(date: .now, text: entry))
    }

    private static func identifier(_ number: Int) -> String { "P" + String(format: "%04d", number) }

    private static func registered(_ shelf: String) -> String {
        Shared.data.words.registered.replacingOccurrences(of: "{shelf}", with: shelf)
    }

    private static func day(_ ago: Int, _ hour: Int, _ minute: Int) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -ago, to: .now) ?? .now
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private static func seeded(_ seed: Shared.Seed) -> Parcel {
        let arrived = day(seed.daysAgo, seed.hour, seed.minute)
        var reminded: Date?
        if let ago = seed.remindedDaysAgo {
            reminded = day(ago, seed.remindedHour ?? 0, seed.remindedMinute ?? 0)
        }
        return Parcel(
            id: identifier(seed.n), trackingNo: seed.trackingNo, flat: seed.flat, carrier: seed.carrier, arrived: arrived,
            shelf: seed.shelf, isLarge: seed.shelf.hasPrefix(Shared.data.patterns.largeShelfPrefix), status: seed.status,
            lastReminded: reminded, note: seed.note, history: [.init(date: arrived, text: registered(seed.shelf))]
        )
    }
}
