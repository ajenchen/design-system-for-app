import AppDesignSystem
import SwiftUI

enum FilterEditorExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "conditions":
            EditFilter(filter: FilterQuery([
                FilterCondition("days", .greaterThanOrEqualTo, .number(7)),
                FilterCondition("status", .equalTo, .anyOf(["可借用", "借出中"])),
            ]))
        case "empty":
            EditFilter(filter: FilterQuery())
        case "typing":
            EditFilter(filter: FilterQuery([FilterCondition("name", .contains, .text("燈"))]))
        case "date":
            EditFilter(filter: FilterQuery([FilterCondition("returned", .equalTo, .date(.today))]))
        case "values":
            EditFilter(filter: FilterQuery(match: .any, [
                FilterCondition("returned", .equalTo, .date(.before(SampleData.today))),
                FilterCondition("name", .contains, .text("燈")),
                FilterCondition("name", .contains, .text("架")),
                FilterCondition("place", .notEqualTo, .anyOf(["studio"])),
                FilterCondition("keeper", .notSet),
                FilterCondition("manual", .equalTo, .yesNo(true)),
            ]))
        case "choice":
            EditFilter(filter: FilterQuery([
                FilterCondition("status", .equalTo, .anyOf(["可借用", "借出中"])),
            ]))
        case "found":
            EditFilter(filter: FilterQuery([
                FilterCondition("event", .equalTo, .anyOf(["stars"]), titles: ["stars": "屋頂觀星夜"]),
            ]), fields: EquipmentFields.all)
        case "gone":
            EditFilter(filter: FilterQuery([
                FilterCondition("place", .equalTo, .anyOf(["studio", "annex"])),
                FilterCondition("keeper", .equalTo, .anyOf(["former"])),
                // Even the field of this one is gone.
                FilterCondition("shelf", .equalTo, .anyOf(["upper"])),
            ]), limit: 3)
        case "longest":
            EditFilter(filter: FilterQuery(match: .any, [
                FilterCondition("event", .equalTo, .anyOf(["stars", "cinema"])),
                FilterCondition("checked", .notEqualTo, .anyOf(["max"])),
                FilterCondition("purpose", .contains, .text("親子木工課要用的手鋸、砂紙、夾具和護目鏡")),
                FilterCondition("checked", .equalTo),
            ]), fields: EquipmentFields.longest)
        case "limit":
            EditFilter(filter: FilterQuery([
                FilterCondition("name", .contains, .text("燈")),
                FilterCondition("name", .contains, .text("腳架")),
                FilterCondition("name", .contains, .text("望遠鏡")),
            ]), limit: 3)
        case "page": OpenSheet()
        case "button": FilterButtons(isNative: false)
        case "button-ios": FilterButtons(isNative: true)
        default: MissingExample(id: id)
        }
    }
}

private struct EditFilter: View {
    @State var filter: FilterQuery
    var fields = EquipmentFields.usual
    var limit: Int?
    @State private var isShown = true

    var body: some View {
        List {}
            .sheet(isPresented: $isShown) {
                FilterEditor($filter, fields: fields, limit: limit)
                    .specSurface()
            }
    }
}

/// The button while the list is filtered, and iOS's own `Toggle` in the same place.
private struct FilterButtons: View {
    let isNative: Bool

    @State private var filter = FilterQuery([FilterCondition("status", .equalTo, .anyOf(["可借用"]))])
    @State private var isShown = false

    private var found: [Equipment] {
        SampleData.equipment.filter { filter.matches($0, EquipmentFields.usual, today: SampleData.today) }
    }

    var body: some View {
        NavigationStack {
            List(found) { EquipmentRow(item: $0) }
                .contentState(
                    found.isEmpty ? .empty("沒有符合的器材", systemImage: "line.3.horizontal.decrease") : .ready
                ) {
                    Button("移除過濾條件") { filter = FilterQuery() }
                }
                .navigationTitle("器材")
                .toolbar {
                    ToolbarItem {
                        if isNative {
                            Toggle("過濾條件", systemImage: "line.3.horizontal.decrease", isOn: .constant(true))
                        } else {
                            FilterButton(isOn: filter.activeCount(in: EquipmentFields.usual) > 0) { isShown = true }
                        }
                    }
                }
        }
        .sheet(isPresented: $isShown) {
            FilterEditor($filter, fields: EquipmentFields.usual)
        }
    }
}

/// A sheet that is open already. The conditions are its next page.
private struct OpenSheet: View {
    @State private var filter = FilterQuery([FilterCondition("status", .equalTo, .anyOf(["可借用"]))])
    @State private var hidesRepairs = true
    @State private var isShown = true

    var body: some View {
        List {}
            .sheet(isPresented: $isShown) {
                NavigationStack {
                    Form {
                        Toggle("隱藏維修中的器材", isOn: $hidesRepairs)
                        NavigationLink("更多過濾條件") {
                            FilterPage($filter, fields: EquipmentFields.usual)
                                .navigationTitle("更多過濾條件")
                        }
                    }
                    .navigationTitle("過濾條件")
                    .navigationBarTitleDisplayMode(.inline)
                }
                .specSurface()
            }
    }
}

private enum EquipmentFields {
    static var usual: [FilterField<Equipment>] {
        [
            .choice("狀態", id: "status", options: LoanStatus.allCases.map {
                FilterOption($0.rawValue, id: $0.id)
            }) { [$0.status.id] },
            .people(
                "保管人", id: "keeper", people: Volunteers.all, suggestions: Volunteers.find(["cheng"])
            ) { $0.keepers },
            .choice("地點", id: "place", options: SampleData.places.map {
                FilterOption($0.name, id: $0.id)
            }) { [$0.place.id] },
            .date("歸還日", id: "returned") { $0.dueDate },
            .number("最長天數", id: "days", unit: "天") { Double($0.longestLoan) },
            .text("名稱", id: "name") { $0.name },
            .yesNo("有說明書", id: "manual") { $0.longestLoan < 14 },
        ]
    }

    static var all: [FilterField<Equipment>] {
        usual + [
            .choice("用在哪個活動", id: "event", search: findEvents) { $0.events },
            .people("借用人", id: "borrower", people: Volunteers.all) { _ in [] },
            .date("購買日", id: "bought") { _ in nil },
            .number("押金", id: "deposit", unit: "元") { Double($0.longestLoan * 100) },
            .text("用途", id: "purpose") { $0.purpose },
        ]
    }

    static var longest: [FilterField<Equipment>] {
        [
            .choice("用在哪個活動", id: "event", options: [
                FilterOption("2027年春季社區開放日的星空觀察", id: "stars"),
                FilterOption("社區電影院和戶外音樂會", id: "cinema"),
            ]) { $0.events },
            .people("最後一次保養時負責檢查的志工", id: "checked", people: Volunteers.longest) { _ in ["cheng"] },
            .text("用途", id: "purpose") { $0.purpose },
        ]
    }

    /// Plays the server.
    private static func findEvents(_ text: String) async throws -> [FilterOption] {
        try await Task.sleep(for: .milliseconds(200))
        let events = [
            FilterOption("屋頂觀星夜", id: "stars"),
            FilterOption("社區電影院", id: "cinema"),
            FilterOption("春天種菜班", id: "planting"),
            FilterOption("親子木工課", id: "woodwork"),
        ]
        return text.isEmpty ? Array(events.prefix(3)) : events.filter { $0.title.localizedStandardContains(text) }
    }
}

private extension Equipment {
    var events: [String] {
        switch id {
        case "telescope", "lantern", "tripod": ["stars"]
        case "projector", "microphone": ["cinema"]
        case "trowel": ["planting"]
        default: []
        }
    }

    /// Who looks after it. Some have nobody.
    var keepers: [String] {
        switch place.id {
        case "studio": ["lan"]
        case "workshop": ["he"]
        case "library", "hall": ["cheng"]
        default: []
        }
    }
}
