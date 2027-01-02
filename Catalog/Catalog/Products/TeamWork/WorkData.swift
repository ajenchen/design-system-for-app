import AppDesignSystem
import Foundation

// The work of a software team that does not exist. People, products and all texts are made up for this catalog.

enum WorkData {
    static let people = [
        Person(id: "zhe", name: "張哲宇", team: "App開發"),
        Person(id: "yu", name: "余品妍", team: "設計"),
        Person(id: "wei", name: "魏廷安", team: "後端開發"),
        Person(id: "mo", name: "莫庭瑋", team: "網站開發"),
        Person(id: "na", name: "藍怡娜", team: "測試"),
        Person(id: "si", name: "施佩君", team: "產品"),
        Person(id: "bei", name: "白書瑜", team: "資料"),
        Person(id: "kai", name: "高凱傑", team: "客服"),
    ]

    static let me = people[0]

    static let projects = [
        Project(id: "MEM", name: "會員app", symbol: "person.text.rectangle", hue: .blue, lead: person("si"), modules: [
            Module(id: "member", name: "會員中心", modules: [
                Module(id: "login", name: "登入", modules: [
                    Module(id: "code", name: "驗證碼"), Module(id: "password", name: "密碼"),
                    Module(id: "passkey", name: "通行密鑰"),
                ]),
                Module(id: "profile", name: "個人資料"),
            ]),
            Module(id: "points", name: "點數", modules: [
                Module(id: "history", name: "點數紀錄"), Module(id: "birthday", name: "生日禮"),
            ]),
            Module(id: "wallet", name: "錢包", modules: [
                Module(id: "card", name: "會員卡"), Module(id: "checkout", name: "結帳頁"),
            ]),
        ]),
        Project(id: "WEB", name: "官網改版", symbol: "globe", hue: .green, lead: person("mo"), modules: [
            Module(id: "home", name: "首頁", modules: [
                Module(id: "hero", name: "主視覺"), Module(id: "news", name: "最新消息"),
            ]),
            Module(id: "shop", name: "商店", modules: [
                Module(id: "product", name: "商品頁"), Module(id: "search", name: "商品搜尋"),
                Module(id: "pay", name: "付款方式"),
            ]),
        ]),
        Project(id: "HLP", name: "客服系統", symbol: "headphones", hue: .orange, lead: person("kai"), modules: [
            Module(id: "chat", name: "對話", modules: [
                Module(id: "message", name: "訊息"), Module(id: "sms", name: "簡訊"),
            ]),
            Module(id: "customer", name: "客人資料"),
        ]),
        Project(
            id: "DAT", name: "資料平台", symbol: "cylinder.split.1x2", hue: .purple, lead: person("bei"),
            isPrivate: true, modules: []
        ),
    ]

    static let items: [WorkItem] = [
        WorkItem(
            id: "MEM-128", project: project("MEM"), title: "驗證碼第二次寄送沒有收到", kind: .bug, status: .doing,
            priority: .high, module: module("MEM", "code"),
            details: formatted(
                """
                第一次的簡訊有收到，按**重新寄送**之後就等不到第二封。
                請先看這兩個地方：
                - 簡訊服務有沒有擋掉太快的第二封
                - app有沒有真的送出第二次
                規則寫在[簡訊服務的說明](https://example.com/sms)。
                改號碼再寄就正常，應該不是手機的問題。
                """
            ),
            assignees: [me, person("wei")], reviewers: [person("mo")], watchers: [person("yu"), person("kai")],
            reporter: person("kai"), reported: hours(-3), updated: hours(-0.5), due: hours(8), start: hours(-3),
            points: 5, labels: ["簡訊", "客人回報"], version: "7.4.1",
            steps: formatted(
                """
                1. 登入頁輸入手機號碼，收第一次驗證碼
                2. 等10秒，按**重新寄送**
                3. 等兩分鐘，看有沒有第二封
                """
            ),
            parent: "MEM-110",
            pictures: [
                .init(id: "p1", name: "等不到的驗證碼", symbol: "ellipsis.message", hue: .turquoise),
                .init(id: "p2", name: "重新寄送的按鈕", symbol: "arrow.clockwise", hue: .blue),
                .init(id: "p3", name: "客人的手機", symbol: "iphone", hue: .amber),
            ],
            notes: [
                .init(id: "n1", author: person("wei"), date: hours(-2), text: "簡訊服務一分鐘內只收一封，第二封被退回來了。"),
                .init(id: "n2", author: person("kai"), date: hours(-1), text: "那客人要等多久才能再按？", isReply: true),
                .init(id: "n3", author: me, date: hours(-0.5), text: "我先把間隔改成60秒，畫面上再加倒數。"),
                .init(
                    id: "n4", author: person("na"), date: hours(-0.3),
                    text: """
                    我用三支手機試了一輪，結果整理在這裡：
                    第一支等20秒再按，第二封沒有來。
                    第二支等70秒再按，兩封都有收到。
                    第三支換一個號碼，馬上就收到。
                    所以跟手機的型號沒有關係，只跟兩次之間隔多久有關。
                    另外，按了重新寄送以後畫面完全沒有變化，會讓人一直按。
                    倒數做好以後我再試一次，順便看網路很慢的時候會怎樣。
                    """,
                    pictures: [.init(id: "p4", name: "三支手機的結果", symbol: "iphone.gen3", hue: .green)]
                ),
            ],
            changes: [
                .start(of: "MEM-128", by: person("kai"), at: hours(-3)),
                .init(id: "c2", author: person("si"), date: hours(-2.5), field: "優先順序", before: "中", after: "高"),
                .init(id: "c3", author: person("si"), date: hours(-2.4), field: "負責人", before: nil, after: "張哲宇、魏廷安"),
                .init(id: "c4", author: me, date: hours(-2), field: "狀態", before: "等待確認", after: "進行中"),
                .init(id: "c5", author: me, date: hours(-1.8), field: "上層工作", before: nil, after: "MEM-110"),
                .init(id: "c6", author: person("kai"), date: hours(-1), field: "照片", before: nil, after: "等不到的驗證碼"),
                .init(
                    id: "c7", author: person("na"), date: hours(-0.5), field: "標題", before: "收不到驗證碼",
                    after: "驗證碼第二次寄送沒有收到"
                ),
            ]
        ),
        item("MEM-129", "查出第二封為什麼沒有寄", .sub, .done, "code", -2.5, ["zhe"], parent: "MEM-128"),
        item("MEM-130", "兩封之間至少隔60秒", .sub, .done, "code", -2.5, ["wei"], parent: "MEM-128"),
        item("MEM-131", "畫面上說明還要等幾秒", .sub, .doing, "code", -2.4, ["zhe"], due: 33, parent: "MEM-128"),
        item("MEM-132", "補上自動測試", .sub, .todo, "code", -2.4, ["na"], due: 57, parent: "MEM-128"),
        item(
            "MEM-127", "深色模式的圖表看不清楚", .bug, .todo, "history", -5, points: 2, watchers: ["na"], isUnread: true
        ),
        item("MEM-126", "會員卡可以放進手機", .story, .merged, "card", -20, ["wei"], due: 56, points: 8),
        item("MEM-125", "登入後偶爾會跳回首頁", .bug, .doing, "passkey", -26, ["mo", "na"], due: 32, parent: "MEM-110"),
        item(
            "MEM-124", "忘記密碼的信要等十分鐘", .bug, .todo, "code", -28, priority: .highest, points: 3,
            watchers: ["na", "si"], isUnread: true
        ),
        item(
            "MEM-123", "生日禮的通知寄了兩次", .bug, .todo, "birthday", -47, ["zhe"], due: -15, points: 2,
            watchers: ["na"], isUnread: true
        ),
        item("MEM-122", "個人資料可以換頭像", .story, .waiting, "profile", -50, ["yu"], due: 80, priority: .low),
        item("MEM-121", "結帳頁在iPad直拿時按鈕被蓋住", .bug, .done, "checkout", -74, ["mo"], by: "zhe", points: 3),
        item("MEM-120", "推播用的憑證換成新的", .task, .done, "history", -98, ["wei"]),
        item("MEM-119", "登入可以用通行密鑰", .story, .done, "passkey", -120, ["wei"], parent: "MEM-110"),
        item("MEM-117", "用社群帳號登入", .story, .cancelled, "passkey", -170, priority: .low, parent: "MEM-110"),
        item("MEM-110", "登入不用再記密碼", .epic, .doing, "passkey", -870, begun: -200, ["si"], due: 344, priority: .high),

        item("WEB-57", "結帳前先驗證手機", .story, .todo, "pay", -30, ["zhe"], due: 80, priority: .high, points: 5,
             isUnread: true),
        item("WEB-56", "主視覺換成春天的版本", .task, .doing, "hero", -52, ["yu"], due: 32),
        item("WEB-55", "有空格的商品名稱搜尋不到", .bug, .todo, "search", -76, ["mo"]),
        item("WEB-54", "商品頁可以放影片", .story, .merged, "product", -99, ["mo"], due: 30, points: 8),
        item("WEB-53", "最新消息可以排時間發布", .story, .done, "news", -124, ["mo"]),

        item("HLP-24", "客服看得到會員的等級", .story, .waiting, "customer", -29, ["zhe"], due: 104),
        item("HLP-23", "簡訊每天的上限加倍", .task, .done, "sms", -31, ["wei"]),
        item("HLP-22", "附件傳完要重新整理才看得到", .bug, .doing, "message", -54, ["mo"], due: 56),
    ]

    /// Older items of the first project, for the pages that load while scrolling.
    static let older: [WorkItem] = [
        item("MEM-116", "隱私權說明換成新版", .task, .waiting, "profile", -650, ["si"]),
        item("MEM-115", "拿掉沒在用的圖片", .task, .todo, "card", -700, ["yu"]),
        item("MEM-114", "註冊可以少填一頁", .story, .done, "profile", -760, ["mo"]),
        item("MEM-113", "點數晚一天才出現", .bug, .done, "history", -810, ["wei"]),
    ]

    /// Writes a text the way people type it: `**bold**`, an empty line between two paragraphs.
    static func formatted(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    /// The modules of all projects.
    static let modules = projects.flatMap(\.leaves)

    /// What people can mark an item with.
    static let labels = ["簡訊", "iOS", "無障礙", "深色模式", "付款", "客人回報", "等外部廠商", "文件"]

    static func person(_ id: String) -> Person { one(id, of: people) }
    static func project(_ id: String) -> Project { one(id, of: projects) }
    static func module(_ project: String, _ id: String) -> Module { one(id, of: self.project(project).leaves) }
    /// Only for an id that comes from here, so it is there.
    private static func one<Item: Identifiable>(_ id: Item.ID, of items: [Item]) -> Item { items.first { $0.id == id }! }
    static func hours(_ hours: Double) -> Date { SampleData.today.addingTimeInterval(hours * 3600) }

    /// - Parameter begun: When it got its state, if that was not soon after it was reported.
    private static func item(
        _ id: String, _ title: String, _ kind: WorkItem.Kind, _ status: WorkItem.Status, _ module: String,
        _ reported: Double, begun: Double? = nil, _ assignees: [String] = [], by reporter: String? = nil,
        due: Double? = nil, priority: WorkItem.Priority = .medium, points: Int? = nil, parent: WorkItem.ID? = nil,
        watchers: [String] = [], isUnread: Bool = false
    ) -> WorkItem {
        let parts = id.split(separator: "-")
        let others = people.filter { $0 != me }
        let reporter = reporter.map(person) ?? others[Int(parts[1])! % others.count]
        var changes = [WorkItem.Change.start(of: id, by: reporter, at: hours(reported))]
        if status != .todo {
            changes.append(
                .init(
                    id: "\(id)-1", author: assignees.first.map(person) ?? reporter,
                    date: hours(begun ?? reported * 0.95), field: "狀態", before: WorkItem.Status.todo.rawValue,
                    after: status.rawValue
                )
            )
        }
        return WorkItem(
            id: id, project: project(String(parts[0])), title: title, kind: kind, status: status, priority: priority,
            module: self.module(String(parts[0]), module), assignees: assignees.map(person),
            watchers: watchers.map(person), reporter: reporter, reported: hours(reported),
            updated: changes.last!.date, due: due.map(hours), points: points, parent: parent, changes: changes,
            isUnread: isUnread
        )
    }
}
