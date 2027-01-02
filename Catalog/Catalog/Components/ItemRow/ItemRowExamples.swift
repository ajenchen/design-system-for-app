import AppDesignSystem
import SwiftUI

enum ItemRowExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "lines": ItemRowLines()
        case "details": ItemRowDetails()
        case "beside": ItemRowBeside()
        case "person": ItemRowPerson()
        case "trailing": ItemRowTrailing()
        case "states": ItemRowStates()
        case "open": ItemRowOpen()
        case "unavailable": ItemRowUnavailable()
        case "unavailable-ios": UnavailableByIOS()
        case "arrows-in-columns": ArrowsInColumns()
        case "message": MessageBesideIOS()
        default: MissingExample(id: id)
        }
    }
}

private struct ItemRowLines: View {
    var body: some View {
        List {
            Section("要帶的器材") {
                ForEach(SampleData.equipment.prefix(3)) { item in
                    NavigationLink(value: item) { EquipmentRow(item: item) }
                }
            }
            Section("一起去的人") {
                ForEach(SampleData.people) { person in
                    ItemRow(person.name, subtitle: person.team) { Avatar(.image(person.face, name: person.name)) }
                }
            }
            Section("出發前") {
                ItemRow("到東館櫃台拿鑰匙", subtitle: "週一到週六\(SampleData.hours(9, 18))")
                ItemRow("把三腳架搬到活動中心，星期五晚上的星空講座要用")
            }
        }
        .navigationDestination(for: Equipment.self) { EquipmentDetail(item: $0) { _, _ in } }
    }
}

private struct ItemRowDetails: View {
    private struct Message: Identifiable {
        let id: Int
        let person: Person
        let subject: String
        let text: String
        let time: String
        var isUnread = false
    }

    private let messages = [
        Message(
            id: 0, person: SampleData.people[1], subject: "望遠鏡可以多借兩天嗎？",
            text: "星期六的雲很多，我們想改到星期一晚上再看一次月亮，還的時候會一起把腳架擦乾淨。",
            time: SampleData.time(9, 12), isUnread: true
        ),
        Message(
            id: 1, person: SampleData.people[2], subject: "工具組少一把小鏟子",
            text: "早上在菜園收工時發現的，應該掉在南瓜那一區。", time: SampleData.day(-1)
        ),
    ]

    var body: some View {
        List {
            Section("訊息") {
                ForEach(messages) { message in
                    NavigationLink {
                    } label: {
                        ItemRow(
                            message.person.name, subtitle: message.subject, value: message.time,
                            isUnread: message.isUnread
                        ) {
                            Avatar(.image(message.person.face, name: message.person.name))
                        } details: {
                            Text(message.text).lineLimit(2)
                        }
                    }
                }
            }
            Section("工作坊") {
                ItemRow(
                    "用回收木料做一張可以收起來的小茶几", subtitle: "\(SampleData.day(5)) \(SampleData.time(14))",
                    tag: Tag("報名中", hue: .green)
                ) {
                    Avatar(.symbol("hammer", hue: .amber), shape: .thing)
                } details: {
                    Text("木工坊 · 還有4個名額")
                }
                ItemRow(
                    "認識春天的星座", subtitle: "\(SampleData.day(11)) \(SampleData.hours(19, 21))",
                    tag: Tag("候補", hue: .orange)
                ) {
                    Avatar(.symbol("moon.stars", hue: .indigo), shape: .thing)
                } details: {
                    Text("活動中心 · 已經額滿，可以候補")
                }
            }
        }
    }
}

/// The row of `messages-unread` once more, with the same words, so that nothing but the row can differ.
private struct MessageBesideIOS: View {
    var body: some View {
        List {
            NavigationLink {
            } label: {
                ItemRow("+1 (888) 555-1212", subtitle: nil, value: "2001/1/1", isUnread: true) {
                    Avatar(.name("John Appleseed"))
                }
            }
            ItemRow("林以澄", subtitle: "沒有連結的一列", value: "2001/1/1", isUnread: true) { Avatar(.name("林以澄")) }
            ItemRow("許家禾", subtitle: "沒有連結，看過了", value: "2001/1/1", isUnread: false) { Avatar(.name("許家禾")) }
        }
        // As the list it is compared with: `messages-list`.
        .listStyle(.plain)
    }
}

private struct ItemRowBeside: View {
    var body: some View {
        List {
            Section("通知") {
                ItemRow(
                    "星期五晚上的星空講座改到屋頂菜園，請從東側的樓梯上去，電梯九點就停了", value: SampleData.time(9, 30)
                ) {
                    Avatar(.symbol("bell"), shape: .thing, size: .inline)
                }
                ItemRow("林以澄把三腳架、望遠鏡和兩盞露營燈都放回攝影棚的櫃子裡了，下一組可以直接去拿") {
                    Avatar(.image(SampleData.face("林以澄"), name: "林以澄"))
                } trailing: {
                    Button("回覆") {}
                }
                NavigationLink {
                } label: {
                    ItemRow(
                        "借用投影機之前，先看活動中心的座位表和電源的位置，再決定要不要延長線", value: SampleData.time(9, 12)
                    )
                }
            }
            Section("工作坊") {
                NavigationLink {
                } label: {
                    ItemRow(
                        "用回收木料做一張可以收起來的小茶几",
                        subtitle: "木工坊，材料費在現場收，記得穿包住腳趾的鞋子",
                        tag: Tag("報名中", hue: .green)
                    ) {
                        Avatar(.symbol("hammer", hue: .amber), shape: .thing)
                    }
                }
                ItemRow("屋頂菜園春天開放日", subtitle: SampleData.day(12)) {
                    Avatar(.url(Painting.garden.file(), name: "屋頂菜園春天開放日"), shape: .thing)
                } details: {
                    Text("可以認養一小塊地，種子和工具都有。下雨就改到下個星期六，前一天晚上會通知。")
                }
            }
        }
        .rows(.fromTop)
    }
}

private struct ItemRowPerson: View {
    private struct Job: Identifiable {
        let id: Int
        let name: String
        let place: String
        /// Their names.
        let people: [String]
    }

    private let jobs = [
        Job(id: 0, name: "把三腳架搬到活動中心", place: "攝影棚", people: ["林以澄"]),
        Job(id: 1, name: "借用投影機之前，先看活動中心的座位表和電源的位置", place: "活動中心", people: ["葉沐恩", "唐語宸"]),
        Job(id: 2, name: "買鉛筆和便條紙", place: "圖書室", people: []),
        Job(id: 3, name: "排好觀星那一晚的椅子", place: "東館屋頂", people: ["石承翰", "方雅雲", "江季恩"]),
        Job(id: 4, name: "搬書到新的書架", place: "圖書室", people: ["許家禾", "鍾柏宇", "蕭若嵐", "溫予暖", "柯宜庭"]),
    ]

    var body: some View {
        List(jobs) { job in
            NavigationLink {
            } label: {
                ItemRow(job.name, subtitle: job.place, people: faces(of: job.people))
            }
        }
        .rows(.fromTop)
    }

    private func faces(of people: [String]) -> [Avatar] {
        people.map { name in
            let label = name == people.first ? "負責的人是\(name)" : name
            return Avatar(.image(SampleData.face(name), name: name), size: .inline, label: label)
        }
    }
}

private struct ItemRowTrailing: View {
    @State private var reminds = true
    @State private var isBorrowed = false

    var body: some View {
        List {
            Section {
                ItemRow("還露營燈", subtitle: "東館櫃台", value: SampleData.time(17, 30))
                NavigationLink {
                } label: {
                    ItemRow("投影機", subtitle: "活動中心", tag: Tag("借出中", hue: .blue))
                }
                NavigationLink {
                } label: {
                    LabeledContent("借用紀錄", value: "3筆")
                }
                Toggle(isOn: $reminds) { ItemRow("歸還提醒", subtitle: "前一天\(SampleData.time(9))") }
            }
            Section {
                ItemRow("補光燈", subtitle: isBorrowed ? "\(SampleData.day(7))歸還" : "攝影棚") {
                    Avatar(.symbol("lightbulb", hue: .yellow), shape: .thing)
                } trailing: {
                    Button(isBorrowed ? "歸還" : "借用") { isBorrowed.toggle() }
                }
                ItemRow("望遠鏡", subtitle: "圖書室") {
                    Avatar(.symbol("binoculars", hue: .blue), shape: .thing)
                } trailing: {
                    Button("借用") {}
                }
            }
        }
        .rows(.fromTop)
    }
}

private struct ItemRowStates: View {
    var body: some View {
        List {
            Section("訊息") {
                NavigationLink {
                } label: {
                    ItemRow(
                        "林以澄", subtitle: "望遠鏡可以多借兩天嗎？", value: SampleData.time(9, 12), isUnread: true
                    ) {
                        Avatar(.image(SampleData.face("林以澄"), name: "林以澄"))
                    }
                }
            }
            Section("通報") {
                NavigationLink {
                } label: {
                    ItemRow(
                        "圖書室的冷氣在滴水", subtitle: "許家禾", tag: Tag("處理中", hue: .blue), priority: .high
                    ) {
                        Avatar(.symbol("fan", hue: .turquoise), shape: .thing)
                    }
                }
                NavigationLink {
                } label: {
                    ItemRow(
                        "活動中心的投影機開不了，換過燈泡也一樣", subtitle: "葉沐恩",
                        tag: Tag("等東館櫃台確認", hue: .orange)
                    ) {
                        Avatar(.symbol("videoprojector", hue: .purple), shape: .thing)
                    }
                }
            }
            Section {
                Toggle(isOn: .constant(false)) { ItemRow("歸還提醒", subtitle: "前一天\(SampleData.time(9))") }
                Toggle(isOn: .constant(false)) { ItemRow("候補通知", subtitle: "輪到你的時候") }
            } header: {
                Text("提醒")
            } footer: {
                Text("要先開啟這台手機的通知，才會收到提醒。")
            }
            .disabled(true)
            Section("附近的工作坊") {
                ForEach(0..<2, id: \.self) { _ in
                    ItemRow("器材的名字在這裡", tag: Tag("可借用")) {
                        Avatar(.symbol("circle"), shape: .thing)
                    }
                }
                .redacted(reason: .placeholder)
                .accessibilityHidden(true)
            }
        }
    }
}

/// The same rows in everything that can be switched off, so that nothing but the row can differ.
private struct UnavailableRows<Row: View>: View {
    @ViewBuilder let row: (_ name: String, _ note: String) -> Row

    var body: some View {
        List {
            Group {
                Section("按鈕") { Button {} label: { row("三腳架", "借出中") }.foregroundStyle(.primary) }
                Section("連結") { NavigationLink {} label: { row("投影機", "維修中") } }
                Section("開關") { Toggle(isOn: .constant(true)) { row("歸還提醒", "前一天\(SampleData.time(9))") } }
                Section("選項") {
                    Picker("取件地點", selection: .constant("")) { row("圖書室", "今天休館").tag("圖書室") }
                        .pickerStyle(.inline)
                        .labelsHidden()
                }
            }
            .disabled(true)
        }
    }
}

private struct ItemRowUnavailable: View {
    var body: some View {
        UnavailableRows { name, note in
            ItemRow(name, subtitle: note) { Avatar(.symbol("shippingbox", hue: .blue), shape: .thing, size: .inline) }
        }
    }
}

/// How pale iOS makes the words and the symbol by itself.
private struct UnavailableByIOS: View {
    var body: some View {
        UnavailableRows { name, note in
            Label {
                VStack(alignment: .leading) {
                    Text(name)
                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "shippingbox").foregroundStyle(.blue)
            }
        }
    }
}

private struct ItemRowOpen: View {
    @State private var open: Equipment.ID?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView {
            List(SampleData.equipment, selection: $open) { item in
                // The link gives the row its arrow where the pages come one after the other.
                NavigationLink(value: item.id) {
                    ItemRow(item.name, subtitle: item.place.name, tag: item.status.tag) {
                        Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                    } details: {
                        if item.status == .onLoan {
                            Text(SampleData.day(-3)).foregroundStyle(ColorToken.errorText)
                        }
                    }
                }
            }
            .navigationTitle("器材")
        } detail: {
            if let item = SampleData.equipment.first(where: { $0.id == open }) {
                EquipmentDetail(item: item) { _, _ in }
            } else {
                NoSelection("未選取器材")
            }
        }
        // Beside the list its first row is open. Where the pages come one after the other, people start with the list.
        .onChange(of: width, initial: true) {
            if width == .regular, open == nil { open = SampleData.equipment.first?.id }
        }
    }
}
