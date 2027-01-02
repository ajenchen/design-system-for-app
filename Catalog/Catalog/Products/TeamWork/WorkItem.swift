import AppDesignSystem
import Foundation

/// One piece of work of a software team: what has to be done, who does it, and how far it is.
struct WorkItem: Identifiable, Hashable {
    /// How large it is. A large one is made of normal ones, and those can have sub-items.
    enum Level: String, CaseIterable, Identifiable {
        case large = "大型工作"
        case normal = "一般工作"
        case sub = "子任務"

        var id: String { rawValue }
    }

    enum Kind: String, CaseIterable, Identifiable {
        case epic = "專題"
        case story = "需求"
        case task = "任務"
        case bug = "錯誤"
        case sub = "子任務"

        var id: String { rawValue }
        var level: Level {
            switch self {
            case .epic: .large
            case .story, .task, .bug: .normal
            case .sub: .sub
            }
        }
        /// When to choose it, in one line.
        var about: String {
            switch self {
            case .epic: "要做好幾週的目標"
            case .story: "使用者看得到的功能"
            case .task: "使用者看不到的工作"
            case .bug: "跟說好的不一樣"
            case .sub: "一天內做得完的步驟"
            }
        }
        var symbol: String {
            switch self {
            case .epic: "square.stack.3d.up"
            case .story: "lightbulb"
            case .task: "checklist"
            case .bug: "ladybug"
            case .sub: "arrow.turn.down.right"
            }
        }
        var hue: Hue {
            switch self {
            case .epic: .magenta
            case .story: .purple
            case .task: .turquoise
            case .bug: .deepOrange
            case .sub: .indigo
            }
        }
    }

    enum Status: String, CaseIterable, Identifiable {
        case todo = "待辦"
        case waiting = "等待確認"
        case doing = "進行中"
        case merged = "等待上線"
        case done = "完成"
        case cancelled = "已取消"

        var id: String { rawValue }
        /// Nobody has to do anything about it any more.
        var isClosed: Bool { self == .done || self == .cancelled }
        /// Round and filled as in App Store Connect, where a clock waits and a tick is done. The empty circle is the one
        /// of Reminders.
        var symbol: String {
            switch self {
            case .todo: "circle"
            case .waiting: "clock.fill"
            case .doing: "circle.lefthalf.filled"
            case .merged: "arrow.up.circle.fill"
            case .done: "checkmark.circle.fill"
            case .cancelled: "xmark.circle.fill"
            }
        }
        /// Says who has to move: somebody works on it, it waits for somebody, it is done. `nil` when nobody does.
        var color: ColorToken? {
            switch self {
            case .doing: .info
            case .waiting, .merged: .warning
            case .done: .success
            case .todo, .cancelled: nil
            }
        }
    }

    /// In the order of importance.
    enum Priority: String, CaseIterable, Identifiable {
        case highest = "最高"
        case high = "高"
        case medium = "中"
        case low = "低"

        var id: String { rawValue }
        /// `nil` for what can wait.
        var symbol: String? {
            switch self {
            case .highest: "exclamationmark.3"
            case .high: "exclamationmark.2"
            case .medium: "exclamationmark"
            case .low: nil
            }
        }
    }

    struct Note: Identifiable, Hashable {
        enum State {
            case sent, sending, failed
        }

        let id: String
        let author: Person
        let date: Date
        var text: String
        var state = State.sent
        /// What it said before it was changed, the oldest first.
        var earlier: [String] = []
        /// Belongs to the last note before it that is no reply.
        var isReply = false
        var pictures: [Photo] = []
    }

    /// What somebody has written but not sent. It waits here when they look at something else in between.
    struct Draft: Hashable {
        struct New: Hashable {
            var text = ""
            var pictures: [Photo] = []
        }

        /// One for everybody, and one for each note that is answered. It stays there when the reply is closed.
        var new: [Note.ID?: New] = [:]
        var answered: Note.ID?
        /// The note that is being changed, and its new words. A new one that was begun before comes back afterwards.
        var edited: Note.ID?
        var newWords = ""
    }

    struct Change: Identifiable, Hashable {
        let id: String
        let author: Person
        let date: Date
        let field: String
        let before: String?
        let after: String?

        /// The first one of every item.
        static func start(of item: WorkItem.ID, by author: Person, at date: Date) -> Self {
            Self(id: "\(item)-0", author: author, date: date, field: "建立", before: nil, after: nil)
        }
    }

    struct Photo: Identifiable, Hashable {
        enum State {
            case ready, uploading, failed
        }

        let id: String
        let name: String
        /// The photos that are there from the beginning are only drawn.
        var symbol = "photo"
        var hue = Hue.blue
        var url: URL?
        var state = State.ready
    }

    /// The key people talk about, such as "MEM-128".
    let id: String
    let project: Project
    var title: String
    var kind: Kind
    var status: Status
    var priority = Priority.medium
    var module: Module?
    var details: AttributedString = ""
    var assignees: [Person] = []
    /// Who looks at the result before it is done.
    var reviewers: [Person] = []
    /// Who hears about news.
    var watchers: [Person] = []
    /// Who wants it. Usually the person who wrote it down.
    var reporter: Person
    var reported: Date
    var updated: Date
    var due: Date?
    var start: Date?
    /// How much work it is, compared with others.
    var points: Int?
    var labels: [String] = []
    /// The version of the app in which it was seen.
    var version = ""
    /// What people have to do to see it.
    var steps: AttributedString = ""
    var design: URL?
    /// The item this one is a part of. The parts of an item are those with it as their parent.
    var parent: WorkItem.ID?
    var pictures: [Photo] = []
    var stars: Int?
    var remark = ""
    var notes: [Note] = []
    var draft = Draft()
    var changes: [Change] = []
    var isUnread = false

    /// Where it opens in a browser. This is what people send each other.
    var link: URL { URL(string: "https://example.com/work/\(id)")! }
}

struct Project: Identifiable, Hashable {
    /// Its short key, the first part of the key of every item.
    let id: String
    let name: String
    let symbol: String
    let hue: Hue
    let lead: Person
    /// Only its members see the items.
    var isPrivate = false
    let modules: [Module]

    /// The modules an item can belong to: those without further levels.
    var leaves: [Module] { modules.flatMap(\.leaves) }
}

/// A part of a product, with smaller parts inside.
struct Module: Identifiable, Hashable {
    let id: String
    let name: String
    var modules: [Module]?

    var leaves: [Module] { modules?.flatMap(\.leaves) ?? [self] }
}
