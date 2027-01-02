import AppDesignSystem
import SwiftUI

enum SelectionListExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "several": SelectSeveral()
        case "limit": SelectSeveral(limit: 2)
        case "one": SelectOne()
        case "none": SelectOneOrNone()
        case "longest": SelectLongest()
        case "levels": SelectFolder()
        case "near-end": SelectRoom()
        case "pushed": ReportToSave()
        case "arrives": SelectWhatArrives()
        case "far-ios": ChosenFarBelow(isNative: true)
        case "far": ChosenFarBelow(isNative: false)
        case "loading": SelectFromServer { try await Task.sleep(for: .seconds(3600)) }
        case "failed": SelectFromServer { throw URLError(.notConnectedToInternet) }
        case "unavailable": SelectWhatIsThere()
        case "unavailable-ios": UnavailableByIOS()
        case "checkmarks-ios": CheckmarksInEverySize(isNative: true)
        case "checkmarks": CheckmarksInEverySize(isNative: false)
        default: MissingExample(id: id)
        }
    }
}

private struct SelectSeveral: View {
    var limit: Int?
    @State private var selection: Set<Place.ID> = ["library", "studio"]

    var body: some View {
        SelectionList(
            SampleData.places, selection: $selection, limit: limit, prompt: "搜尋地點",
            matches: { $0.name.localizedStandardContains($1) },
            row: { ItemRow($0.name, subtitle: $0.hours) }
        )
    }
}

private struct SelectWhatIsThere: View {
    /// The drill was chosen before it broke.
    @State private var selection: Set<Equipment.ID> = ["tripod", "drill"]

    var body: some View {
        SelectionList(
            SampleData.equipment, selection: $selection, prompt: "搜尋器材",
            isEnabled: { $0.status == .available },
            matches: { $0.name.localizedStandardContains($1) },
            row: { item in
                ItemRow(
                    item.name, subtitle: item.place.name, value: item.status == .available ? nil : item.status.rawValue
                ) {
                    Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                }
            }
        )
        .rows(.fromTop)
    }
}

private struct SelectOne: View {
    @State private var selection: Equipment.ID? = "tripod"

    private var recent: [Equipment] { SampleData.equipment.filter { ["tripod", "microphone"].contains($0.id) } }

    var body: some View {
        SelectionList(
            from: .sections([
                SelectionSection("最近借過", recent),
                SelectionSection("其他器材", SampleData.equipment.filter { !recent.contains($0) }),
            ], matches: { $0.name.localizedStandardContains($1) }),
            selection: $selection, prompt: "搜尋器材",
            isEnabled: { $0.status == .available },
            row: { item in
                ItemRow(item.name, value: item.status == .available ? nil : item.status.rawValue) {
                    Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing, size: .inline)
                }
            }
        )
    }
}

private struct SelectOneOrNone: View {
    @State private var selection: Place.ID?

    var body: some View {
        SelectionList(
            SampleData.places, selection: $selection, none: "無", prompt: "搜尋地點",
            matches: { $0.name.localizedStandardContains($1) },
            row: { ItemRow($0.name, subtitle: $0.hours) }
        )
    }
}

/// People gave these names, and here is the only place to read them, so nothing is cut.
private struct SelectLongest: View {
    private struct Event: Identifiable {
        let id: String
        let name: String
        let place: String
    }

    @State private var selection: Set<Event.ID> = ["open-day"]

    private let events = [
        Event(
            id: "open-day", name: "2027年春季社區開放日：親子木工、麵包烘焙、星空觀察和舊物市集的器材借用",
            place: "\(SampleData.day(4)) \(SampleData.hours(9, 17))，大禮堂、木工坊、烘焙教室和屋頂菜園"
        ),
        Event(
            id: "evening", name: "水電志工的進階訓練：從認識配電箱到自己更換浴室的水龍頭和蓮蓬頭",
            place: "4月每週三\(SampleData.time(19))，地下室的維修教室，雨天照常"
        ),
        Event(id: "market", name: "舊物市集", place: SampleData.day(55)),
    ]

    var body: some View {
        SelectionList(
            events, selection: $selection, prompt: "搜尋活動",
            matches: { $0.name.localizedStandardContains($1) },
            row: { ItemRow($0.name, subtitle: $0.place) }
        )
        .rows(.fromTop)
    }
}

private struct Folder: Identifiable {
    let id: String
    let name: String
    var folders: [Folder]?

    static let all = [
        Folder(id: "events", name: "活動紀錄", folders: [
            Folder(id: "2027", name: "2027年", folders: [
                Folder(id: "spring", name: "春季工作坊"), Folder(id: "stars", name: "星空觀察"),
            ]),
            Folder(id: "2026", name: "2026年", folders: [Folder(id: "market", name: "舊物市集")]),
        ]),
        Folder(id: "manuals", name: "器材說明書", folders: [Folder(id: "wood", name: "木工坊")]),
        Folder(id: "forms", name: "表單"),
    ]

    static func name(of id: ID?, in folders: [Folder] = all) -> String? {
        for folder in folders {
            if let name = folder.id == id ? folder.name : name(of: id, in: folder.folders ?? []) { return name }
        }
        return nil
    }
}

private struct SelectFolder: View {
    @State private var selection: Folder.ID? = "spring"

    var body: some View {
        SelectionList(
            from: .tree(Folder.all, children: \.folders, title: \.name), selection: $selection, prompt: "搜尋資料夾"
        ) { folder in
            Label(folder.name, systemImage: "folder")
        }
    }
}

/// The list is a page of its own: whoever chooses is back at once. The field opens its keyboard only the first time,
/// because the keyboard would cover what was just chosen.
private struct ReportToSave: View {
    @State private var name = ""
    @State private var folder: Folder.ID?
    @State private var hasBegun = false
    @FocusState private var isWriting: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("名稱", text: $name).focused($isWriting)
                NavigationLink {
                    SelectionList(
                        from: .load {
                            try await Task.sleep(for: .seconds(1))
                            return .tree(Folder.all, children: \.folders, title: \.name)
                        },
                        selection: $folder, none: "無", prompt: "搜尋資料夾"
                    ) { folder in
                        Label(folder.name, systemImage: "folder")
                    }
                    .dismissesAfterChoice()
                    .navigationTitle("資料夾")
                } label: {
                    LabeledContent("資料夾", value: Folder.name(of: folder) ?? "無")
                }
            }
            .navigationTitle("新增紀錄")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                guard !hasBegun else { return }
                hasBegun = true
                isWriting = true
            }
        }
    }
}

/// The list cannot be searched, which nobody knows before it is here.
private struct SelectWhatArrives: View {
    @State private var selection: Place.ID?

    var body: some View {
        SelectionList(
            from: .load {
                try await Task.sleep(for: .seconds(8))
                return .sections([SelectionSection(SampleData.places)])
            },
            selection: $selection, none: "無"
        ) { (place: Place) in ItemRow(place.name) }
    }
}

/// The only level is the last row above the lower edge of an iPhone.
private struct SelectRoom: View {
    private struct Room: Identifiable {
        let name: String
        var rooms: [Room]?
        var id: String { name }
    }

    @State private var selection: Room.ID?

    private let rooms: [Room] = [
        "大禮堂", "圖書室", "攝影棚", "木工坊", "烘焙教室", "陶藝教室", "錄音室", "會議室", "兒童遊戲室", "值班櫃台", "停車場",
    ].map { Room(name: $0) } + [
        Room(name: "屋頂", rooms: ["菜園", "觀星平台", "工具間", "曬衣場"].map { Room(name: $0) }),
    ]

    var body: some View {
        SelectionList(
            from: .tree(rooms, children: \.rooms, title: \.name), selection: $selection, prompt: "搜尋場地",
            isEnabled: { $0.rooms == nil }
        ) { Text($0.name) }
    }
}

/// Whether the page that opens begins at what is chosen, when that is far below.
private struct ChosenFarBelow: View {
    private struct Session: Identifiable {
        let id: Int
        var name: String { "第\(id)場" }
    }

    let isNative: Bool

    @State private var chosen: Int? = 35

    private let sessions = (1...40).map { Session(id: $0) }

    var body: some View {
        NavigationStack {
            Form {
                if isNative {
                    Picker("場次", selection: $chosen) {
                        ForEach(sessions) { Text($0.name).tag(Optional($0.id)) }
                    }
                    .pickerStyle(.navigationLink)
                } else {
                    NavigationLink {
                        SelectionList(sessions, selection: $chosen) { Text($0.name) }
                            .navigationTitle("場次")
                    } label: {
                        LabeledContent("場次", value: chosen.map { "第\($0)場" } ?? "")
                    }
                }
            }
            .navigationTitle("預約")
        }
    }
}

/// What iOS makes of a row that cannot be chosen, by the way it is written.
private struct UnavailableByIOS: View {
    @State private var chosen: Set<String> = ["可以選"]

    var body: some View {
        List(selection: allowed) {
            Text("可以選").tag("可以選")
            Text("selectionDisabled").selectionDisabled().tag("selectionDisabled")
            Text("disabled").disabled(true).tag("disabled")
            Text("不收").tag("不收")
            Text("也可以選").tag("也可以選")
            Section {
                Button {} label: {
                    VStack(alignment: .leading) {
                        Text("停用的按鈕")
                        Text("第二行").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)
                .disabled(true)
            }
        }
        .environment(\.editMode, .constant(.active))
    }

    private var allowed: Binding<Set<String>> {
        Binding { chosen } set: { chosen = $0.intersection(["可以選", "也可以選"]) }
    }
}

private struct SelectFromServer: View {
    /// Never answers, or fails, so that the picture shows it.
    let answer: @MainActor () async throws -> Void

    @State private var selection: Set<Place.ID> = []

    var body: some View {
        SelectionList(
            from: .search { _ in
                try await answer()
                return []
            },
            selection: $selection, prompt: "搜尋地點",
            row: { (place: Place) in ItemRow(place.name, subtitle: place.hours) }
        )
    }
}

/// The same rows twice, by iOS and by us, for `SelectionList.measures.json`.
private struct CheckmarksInEverySize: View {
    private static let sizes: [(name: String, size: DynamicTypeSize)] = [
        ("一般", .large), ("特大", .xxxLarge), ("輔助一", .accessibility1), ("輔助二", .accessibility2),
        ("輔助三", .accessibility3), ("輔助四", .accessibility4), ("輔助五", .accessibility5),
    ]

    let isNative: Bool

    var body: some View {
        List {
            ForEach(Self.sizes, id: \.name) { name, size in
                // A list gives its rows a font that is already as large as the text of the phone.
                row(name).font(.body).dynamicTypeSize(size)
            }
        }
    }

    @ViewBuilder private func row(_ name: String) -> some View {
        if isNative {
            Picker(name, selection: .constant(name)) { Text(name).tag(name) }
                .pickerStyle(.inline)
                .labelsHidden()
        } else {
            Toggle(name, isOn: .constant(true)).toggleStyle(.checkmark)
        }
    }
}
