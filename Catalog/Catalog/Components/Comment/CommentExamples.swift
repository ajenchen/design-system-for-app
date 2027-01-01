import AppDesignSystem
import SwiftUI

enum CommentExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "thread": OneThread()
        case "photos": CommentPhotos()
        case "menu": CommentMenu()
        case "states": CommentStates()
        case "versions": EarlierVersions()
        case "composer": WritingComment()
        case "sending": SendingComment()
        case "empty": OwnComment(text: "")
        case "typing": OwnComment(text: "明天")
        case "long": OwnComment(text: longText)
        case "answering": Answering()
        case "editing": Answering(isEditing: true)
        case "spoken": SpokenBehindThread()
        case let way where way.hasPrefix("trial-"): FoldTrialPage(way: way) { Answering(isEditing: true) }
        default: MissingExample(id: id)
        }
    }
}

private let people = SampleData.people.map(\.item)
private let he = people[0]
private let cheng = people[1]
private let mu = people[2]

private func ago(minutes: Int) -> Date {
    SampleData.today.addingTimeInterval(TimeInterval(-60 * minutes))
}

/// 「刪除」 asks at the comment and takes it away. None of these has replies, which would go too.
private struct MyComment: View {
    let text: AttributedString
    let date: Date
    var status = CommentStatus.posted
    var photos: [String] = []

    @State private var asks = false
    @State private var isDeleted = false

    var body: some View {
        if !isDeleted {
            Comment(text, by: he, at: date, status: status) {
                Button("回覆", systemImage: "arrowshape.turn.up.left") {}
                Button("編輯", systemImage: "pencil") {}
                Button("拷貝", systemImage: "document.on.document") {}
                Divider()
                Button("刪除", systemImage: "trash", role: .destructive) { asks = true }
            } attachments: {
                if !photos.isEmpty {
                    AttachmentGrid {
                        ForEach(photos, id: \.self) { FieldPhoto(symbol: $0, contentMode: .fill) }
                    }
                }
            }
            .confirmationDialog("要刪除這則留言嗎？", isPresented: $asks, titleVisibility: .visible) {
                Button("刪除留言", role: .destructive) { withAnimation { isDeleted = true } }
            }
        }
    }
}

private struct OtherActions: View {
    var body: some View {
        Button("回覆", systemImage: "arrowshape.turn.up.left") {}
        Button("拷貝", systemImage: "document.on.document") {}
    }
}

private struct Said: Identifiable {
    let id: String
    let author: PersonItem
    let date: Date
    var text: AttributedString
    /// What it said before it was changed.
    var earlier: [AttributedString] = []
    var photos: [String] = []

    var status: CommentStatus { earlier.isEmpty ? .posted : .edited(earlier: earlier) }

    /// What somebody has just written.
    static func now(_ text: String, photos: [String] = []) -> Said {
        let words = AttributedString(text.trimmingCharacters(in: .whitespacesAndNewlines))
        return Said(id: UUID().uuidString, author: he, date: SampleData.today, text: words, photos: photos)
    }
}

/// The comments of a page, then those that somebody sends there. The list goes to each new one, as in Messages.
private struct Conversation<Before: View>: View {
    let sent: [Said]
    @ViewBuilder let before: Before
    var status: (Said) -> CommentStatus = { _ in .posted }

    var body: some View {
        ScrollViewReader { list in
            List {
                before
                ForEach(sent) { said in
                    MyComment(text: said.text, date: said.date, status: status(said), photos: said.photos)
                }
            }
            .columnMargins()
            .safeAreaPadding(.bottom)
            .onChange(of: sent.last?.id) { _, id in
                guard let id else { return }
                // The list has to know the new row first.
                Task { withAnimation { list.scrollTo(id, anchor: .bottom) } }
            }
        }
    }
}

/// A photo that is sent along, in the field and in the comment.
private struct FieldPhoto: View {
    let symbol: String
    let contentMode: ContentMode
    var remove: (() -> Void)?

    var body: some View {
        AttachmentThumbnail(symbol == "stairs" ? "樓梯" : "壞掉的燈", remove: remove) {
            DrawnPhoto(symbol, symbol == "stairs" ? .amber : .yellow)
                .aspectRatio(symbol == "stairs" ? 3 / 4 : 4 / 3, contentMode: contentMode)
        }
    }
}

private struct OneThread: View {
    private let tripod = [
        Said(id: "1", author: cheng, date: ago(minutes: 60 * 21), text: "星期六的觀星活動，望遠鏡還缺一支腳架，有人知道放哪裡嗎？"),
        Said(id: "2", author: he, date: ago(minutes: 60 * 20), text: "在攝影棚的櫃子裡，最下面一層。"),
        Said(id: "3", author: cheng, date: ago(minutes: 60 * 19), text: OneThread.asking),
    ]

    var body: some View {
        List {
            CommentThread(tripod) { said in
                if said.author == he {
                    MyComment(text: said.text, date: said.date)
                } else {
                    Comment(said.text, by: said.author, at: said.date) { OtherActions() }
                }
            }
            Comment("場地先看好了，屋頂比中庭暗很多。", by: mu, at: ago(minutes: 32)) { OtherActions() }
        }
    }

    /// The name of a person is bold, as in Messages.
    private static var asking: AttributedString {
        var name = AttributedString("葉沐恩")
        name.inlinePresentationIntent = .stronglyEmphasized
        return name + AttributedString("，你星期五有空一起去搬嗎？")
    }
}

private struct CommentPhotos: View {
    var body: some View {
        List {
            Comment("場地先看好了，屋頂比中庭暗很多。", by: mu, at: ago(minutes: 32)) {
                OtherActions()
            } attachments: {
                AttachmentGrid { photo("屋頂的夜空", "moon.stars", .indigo, 4 / 3) }
            }
            Comment("上去的路這樣走。", by: cheng, at: ago(minutes: 20)) {
                OtherActions()
            } attachments: {
                AttachmentGrid {
                    photo("上去的樓梯", "stairs", .amber, 3 / 4)
                    photo("屋頂的門", "door.left.hand.open", .turquoise, 3 / 4)
                }
            }
        }
    }

    private func photo(_ name: String, _ symbol: String, _ hue: Hue, _ proportions: CGFloat) -> some View {
        AttachmentThumbnail(name, open: {}) {
            DrawnPhoto(symbol, hue).aspectRatio(proportions, contentMode: .fill)
        }
    }
}

private struct EarlierVersions: View {
    var body: some View {
        List {
            MyComment(text: "改成星期四下午兩點集合。", date: ago(minutes: 95), status: .edited(earlier: earlier))
            Comment("收到，我下午去確認。", by: mu, at: ago(minutes: 5)) { OtherActions() }
        }
    }

    private let earlier: [AttributedString] = ["改成星期三下午兩點集合。", "改成星期四中午集合。"]
}

private struct CommentMenu: View {
    var body: some View {
        List {
            MyComment(text: "投影機的線我放回活動中心了。", date: ago(minutes: 12))
            Comment("收到，我下午去確認。", by: mu, at: ago(minutes: 5)) {
                OtherActions()
            }
        }
    }
}

private struct CommentStates: View {
    @State private var again: CommentStatus?

    var body: some View {
        List {
            Section("改過") {
                MyComment(text: "改成星期四下午兩點集合。", date: ago(minutes: 95), status: .edited())
            }
            Section("傳送中") {
                MyComment(text: "我也去，順便拿之前借的梯子。", date: SampleData.today, status: .sending)
            }
            Section("尚未送達") {
                MyComment(text: "那我負責開門。", date: SampleData.today, status: again ?? .failed(retry: sendAgain))
            }
        }
    }

    /// It arrives this time.
    private func sendAgain() async {
        again = .sending
        try? await Task.sleep(for: .seconds(2))
        again = .posted
    }
}

/// More than fits on the page, so that something scrolls under the field.
private struct ChairTalk: View {
    var body: some View {
        Comment("星期五有人可以幫忙搬椅子嗎？大概二十張。", by: mu, at: ago(minutes: 50)) {
            OtherActions()
        }
        Comment("我可以，下班以後過去。", by: cheng, at: ago(minutes: 41)) {
            OtherActions()
        }
        Comment("椅子在西館櫃台後面的倉庫，鑰匙跟櫃台拿。", by: mu, at: ago(minutes: 38)) {
            OtherActions()
        }
        Comment("推車我借好了，一次可以放八張。", by: cheng, at: ago(minutes: 33)) { OtherActions() }
        MyComment(text: "那我們走後面的斜坡，不要走樓梯。", date: ago(minutes: 30))
        Comment("後門六點會鎖，要先跟管理員說。", by: mu, at: ago(minutes: 27)) { OtherActions() }
        Comment("我去說，順便借延長線。", by: cheng, at: ago(minutes: 21)) { OtherActions() }
        Comment("椅子擺成四排，中間留走道。", by: mu, at: ago(minutes: 16)) { OtherActions() }
        MyComment(text: "好，我把位置畫在白板上。", date: ago(minutes: 8))
    }
}

/// What is sent needs its time, and every second one does not arrive at first.
private struct SendingComment: View {
    @State private var text = ""
    @State private var sent: [Said] = []
    @State private var states: [String: CommentStatus] = [:]

    var body: some View {
        Conversation(sent: sent) {
            ChairTalk()
        } status: { said in
            states[said.id] ?? .sending
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text) {
                let said = Said.now(text), fails = !sent.count.isMultiple(of: 2)
                sent.append(said)
                text = ""
                Task { await deliver(said.id, fails: fails) }
            } buttons: {
                Button("加入照片", systemImage: "plus") {}
            }
        }
    }

    private func deliver(_ id: String, fails: Bool = false) async {
        states[id] = .sending
        try? await Task.sleep(for: .seconds(2))
        states[id] = fails ? .failed { await deliver(id) } : .posted
    }
}

private struct WritingComment: View {
    @State private var text = "樓梯的燈壞了一盞，我先拿補光燈頂著。\n星期五以前要換好，不然晚上搬器材很危險。"
    @State private var photos = ["lightbulb", "stairs"]
    @State private var sent: [Said] = []

    var body: some View {
        Conversation(sent: sent) {
            ChairTalk()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text) {
                sent.append(.now(text, photos: photos))
                text = ""
                photos = []
            } buttons: {
                Button("加入照片", systemImage: "plus") {}
            } attachments: {
                ForEach(photos, id: \.self) { symbol in
                    FieldPhoto(symbol: symbol, contentMode: .fit) { photos.removeAll { $0 == symbol } }
                }
            }
        }
    }
}

private let longText = """
    星期六的觀星活動，我把要準備的都列在這裡：
    望遠鏡兩支，腳架三支，都在攝影棚的櫃子裡。
    野餐墊跟東館櫃台借，先登記名字。
    紅光手電筒要換電池，一共八支。
    屋頂的燈四點以前要請管理員關掉。
    樓梯的燈壞了一盞，先用補光燈頂著。
    下雨的話改到木工坊，投影機我會先架好。
    椅子二十張，從西館後面的倉庫搬。
    簽到表印兩份，一份貼在門口。
    熱水壺和紙杯放在走廊的桌上。
    小朋友的星座卡還差五張，我明天補印。
    結束以後九點半收拾，十點鎖門。
    鑰匙還給東館櫃台，不要放在信箱。
    器材照原來的位置放回去，拍一張照片傳上來。
    有人想提早到的話，跟我說一聲。
    停車場只到九點，開車的人先去換票。
    無線麥克風的電池也請順便檢查。
    最後離開的人記得關窗戶。
    還缺兩個人幫忙指路，有空的請在下面回覆。
    忘記的我再補上，謝謝大家。
    """

private struct OwnComment: View {
    @State var text: String
    @State private var sent: [Said] = []

    var body: some View {
        Conversation(sent: sent) {
            Comment("星期六要準備什麼？", by: mu, at: ago(minutes: 15)) { OtherActions() }
        }
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text) {
                sent.append(.now(text))
                text = ""
            } buttons: {
                Button("加入照片", systemImage: "plus") {}
            }
        }
    }
}

private struct Answering: View {
    var isEditing = false
    @State private var talks = [
        [
            Said(id: "1", author: cheng, date: ago(minutes: 26), text: "星期五我先去開門，還需要帶什麼嗎？"),
            // It has been changed once before.
            Said(id: "2", author: he, date: ago(minutes: 18), text: "帶延長線，兩條。", earlier: ["帶延長線。"]),
        ],
        [Said(id: "3", author: mu, date: ago(minutes: 9), text: "鑰匙在東館櫃台，找值班的人拿。")],
    ]
    @State private var text = ""
    @State private var answered: String?
    @State private var edited: String?
    @State private var words = ""

    var body: some View {
        List {
            ForEach(talks, id: \.first?.id) { talk in
                CommentThread(talk) { said in
                    Comment(said.text, by: said.author, at: said.date, status: status(of: said)) {
                        if said.author == he {
                            Button("編輯", systemImage: "pencil") { edit(said) }
                        } else {
                            Button("回覆", systemImage: "arrowshape.turn.up.left") { answered = said.id }
                        }
                    }
                    .disabled(edited != nil && edited != said.id)
                }
            }
        }
        .columnMargins()
        .replyThread(item: $answered) { id in
            CommentThread(talks.first { talk in talk.contains { $0.id == id } } ?? []) { said in
                Comment(said.text, by: said.author, at: said.date, status: said.status)
            }
        }
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text, isReply: answered != nil, send: send) {
                Button("加入照片", systemImage: "plus") {}
            }
            .disabled(edited != nil)
        }
        .onAppear { if isEditing { edit(talks[0][1]) } }
    }

    private func status(of said: Said) -> CommentStatus {
        guard said.id == edited else { return said.status }
        return .editing($words, earlier: said.earlier, send: saveEdit) { edited = nil }
    }

    private func edit(_ said: Said) {
        words = String(said.text.characters)
        edited = said.id
    }

    private func saveEdit() {
        let new = AttributedString(words.trimmingCharacters(in: .whitespacesAndNewlines))
        for talk in talks.indices {
            for index in talks[talk].indices where talks[talk][index].id == edited && talks[talk][index].text != new {
                talks[talk][index].earlier.append(talks[talk][index].text)
                talks[talk][index].text = new
            }
        }
        edited = nil
    }

    /// A reply goes below the others, everything else to the end.
    private func send() {
        withAnimation {
            if let talk = talks.firstIndex(where: { talk in talk.contains { $0.id == answered } }) {
                talks[talk].append(.now(text))
            } else {
                talks.append([.now(text)])
            }
        }
        text = ""
        answered = nil
    }
}
