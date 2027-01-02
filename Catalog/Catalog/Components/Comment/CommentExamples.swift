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

/// What everybody can do with a comment, and what only its author can: Comment.spec.md.
private struct CommentActions: View {
    var reply: () -> Void = {}
    var edit: (() -> Void)?
    var delete: (() -> Void)?

    var body: some View {
        Button("回覆", systemImage: "arrowshape.turn.up.backward", action: reply)
        if let edit { Button("編輯", systemImage: "pencil", action: edit) }
        Button("拷貝", systemImage: "document.on.document") {}
        if let delete {
            Divider()
            Button("刪除", systemImage: "trash", role: .destructive, action: delete)
        }
    }
}

private extension View {
    /// 「刪除」 asks at the comment. The replies to it go with it.
    func asksToDelete(_ asks: Binding<Bool>, hasReplies: Bool = false, delete: @escaping () -> Void) -> some View {
        let question = hasReplies ? "要刪除這則留言和它的回覆嗎？" : "要刪除這則留言嗎？"
        return confirmationDialog(question, isPresented: asks, titleVisibility: .visible) {
            Button("刪除留言", role: .destructive) { withAnimation(.default, delete) }
        }
    }
}

/// None of these has replies.
private struct MyComment: View {
    let text: AttributedString
    let date: Date
    var status = CommentStatus.posted
    var photos: [String] = []
    /// What goes with it, such as the group that it is alone in. By itself the comment goes.
    var delete: (() -> Void)?

    @State private var asks = false
    @State private var isDeleted = false

    var body: some View {
        if !isDeleted {
            Comment(text, by: he, at: date, status: status) {
                CommentActions(edit: {}, delete: { asks = true })
            } attachments: {
                SentPhotos(symbols: photos)
            }
            .asksToDelete($asks) { if let delete { delete() } else { isDeleted = true } }
        }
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

/// The list goes to each new comment, as in Messages.
struct GoesToNewest<ID: Hashable>: ViewModifier {
    let newest: ID?

    func body(content: Content) -> some View {
        ScrollViewReader { list in
            content.onChange(of: newest) { _, id in
                guard let id else { return }
                // The list has to know the new row first.
                Task { withAnimation { list.scrollTo(id, anchor: .bottom) } }
            }
        }
    }
}

/// The comments of a page, then those that somebody sends there.
private struct Conversation<Before: View>: View {
    let sent: [Said]
    @ViewBuilder let before: Before
    var status: (Said) -> CommentStatus = { _ in .posted }

    var body: some View {
        List {
            before
            ForEach(sent) { said in
                MyComment(text: said.text, date: said.date, status: status(said), photos: said.photos)
            }
        }
        .columnMargins()
        .safeAreaPadding(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .modifier(GoesToNewest(newest: sent.last?.id))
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
                    Comment(said.text, by: said.author, at: said.date) { CommentActions() }
                }
            }
            Comment("場地先看好了，屋頂比中庭暗很多。", by: mu, at: ago(minutes: 32)) { CommentActions() }
        }
    }

    /// The name of a person is bold, as in Messages.
    private static var asking: AttributedString {
        var name = AttributedString("葉沐恩")
        name.inlinePresentationIntent = .stronglyEmphasized
        return name + AttributedString("，你星期五有空一起去搬嗎？")
    }
}

private struct SentPhotos: View {
    let symbols: [String]

    var body: some View {
        if !symbols.isEmpty {
            AttachmentGrid { ForEach(symbols, id: \.self) { FieldPhoto(symbol: $0, contentMode: .fill) } }
        }
    }
}

private struct CommentPhotos: View {
    var body: some View {
        List {
            Comment("場地先看好了，屋頂比中庭暗很多。", by: mu, at: ago(minutes: 32)) {
                CommentActions()
            } attachments: {
                AttachmentGrid { photo("屋頂的夜空", "moon.stars", .indigo, 4 / 3) }
            }
            Comment("上去的路這樣走。", by: cheng, at: ago(minutes: 20)) {
                CommentActions()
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
            Comment("收到，我下午去確認。", by: mu, at: ago(minutes: 5)) { CommentActions() }
        }
    }

    private let earlier: [AttributedString] = ["改成星期三下午兩點集合。", "改成星期四中午集合。"]
}

private struct CommentMenu: View {
    var body: some View {
        List {
            MyComment(text: "投影機的線我放回活動中心了。", date: ago(minutes: 12))
            Comment("收到，我下午去確認。", by: mu, at: ago(minutes: 5)) {
                CommentActions()
            }
        }
    }
}

private struct CommentStates: View {
    @State private var again: CommentStatus?
    /// A group that lost its only comment goes too, or its title would stand there alone.
    @State private var deleted: Set<String> = []

    var body: some View {
        List {
            group("改過", "改成星期四下午兩點集合。", ago(minutes: 95), .edited())
            group("傳送中", "我也去，順便拿之前借的梯子。", SampleData.today, .sending)
            group("尚未送達", "那我負責開門。", SampleData.today, again ?? .failed(retry: sendAgain))
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ text: AttributedString, _ date: Date, _ status: CommentStatus) -> some View {
        if !deleted.contains(title) {
            Section(title) { MyComment(text: text, date: date, status: status) { deleted.insert(title) } }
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
            CommentActions()
        }
        Comment("我可以，下班以後過去。", by: cheng, at: ago(minutes: 41)) {
            CommentActions()
        }
        Comment("椅子在西館櫃台後面的倉庫，鑰匙跟櫃台拿。", by: mu, at: ago(minutes: 38)) {
            CommentActions()
        }
        Comment("推車我借好了，一次可以放八張。", by: cheng, at: ago(minutes: 33)) { CommentActions() }
        MyComment(text: "那我們走後面的斜坡，不要走樓梯。", date: ago(minutes: 30))
        Comment("後門六點會鎖，要先跟管理員說。", by: mu, at: ago(minutes: 27)) { CommentActions() }
        Comment("我去說，順便借延長線。", by: cheng, at: ago(minutes: 21)) { CommentActions() }
        Comment("椅子擺成四排，中間留走道。", by: mu, at: ago(minutes: 16)) { CommentActions() }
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
            Comment("星期六要準備什麼？", by: mu, at: ago(minutes: 15)) { CommentActions() }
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

/// What somebody has written and not sent yet, with the photos that go along.
private struct Draft {
    var text = ""
    var photos: [String] = []
}

private struct Answering: View {
    /// Whether somebody begins to change a comment at once.
    @State var isEditing = false
    @State private var talks = [
        [
            Said(id: "1", author: cheng, date: ago(minutes: 26), text: "星期五我先去開門，還需要帶什麼嗎？"),
            // It has been changed once before.
            Said(id: "2", author: he, date: ago(minutes: 18), text: "帶延長線，兩條。", earlier: ["帶延長線。"]),
        ],
        [Said(id: "3", author: mu, date: ago(minutes: 9), text: "鑰匙在東館櫃台，找值班的人拿。")],
    ]
    /// What is written for everybody, and for each thread what is written there. In one place for both, what everybody
    /// should read would be sent as a reply.
    @State private var drafts: [String?: Draft] = [:]
    /// The first comment of the thread.
    @State private var answered: String?
    @State private var newest: String?
    @State private var edited: String?
    @State private var words = ""
    @State private var asked: String?

    var body: some View {
        List {
            ForEach(talks, id: \.first?.id) { talk in
                CommentThread(talk) { said in
                    Comment(said.text, by: said.author, at: said.date, status: status(of: said)) {
                        let isOwn = said.author == he
                        CommentActions(
                            reply: { answered = talk.first?.id }, edit: isOwn ? { edit(said) } : nil,
                            delete: isOwn ? { asked = said.id } : nil
                        )
                    } attachments: {
                        SentPhotos(symbols: said.photos)
                    }
                    .asksToDelete(asks(about: said), hasReplies: talk.count > 1 && talk.first?.id == said.id) {
                        delete(said)
                    }
                    .disabled(edited != nil && edited != said.id)
                    .onAppear { beginEditing(said) }
                }
            }
        }
        .columnMargins()
        .replyThread(item: $answered) { id in
            CommentThread(talks.first { $0.first?.id == id } ?? []) { said in
                Comment(said.text, by: said.author, at: said.date, status: said.status, attachments: {
                    SentPhotos(symbols: said.photos)
                })
            }
        }
        .safeAreaPadding(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .modifier(GoesToNewest(newest: newest))
        .safeAreaBar(edge: .bottom) {
            // Of this thread also when a photo comes after somebody has gone back.
            let draft = Binding { [answered] in
                drafts[answered] ?? Draft()
            } set: { [answered] in
                drafts[answered] = $0
            }
            CommentComposer(text: draft.text, isReply: answered != nil, send: send) {
                // The catalog contains no photos, so one is drawn. An app has an `AddPhotosMenu` here.
                Button("加入照片", systemImage: "plus") { draft.wrappedValue.photos = ["stairs"] }
            } attachments: {
                ForEach(draft.wrappedValue.photos, id: \.self) { symbol in
                    FieldPhoto(symbol: symbol, contentMode: .fit) {
                        draft.wrappedValue.photos.removeAll { $0 == symbol }
                    }
                }
            }
            .disabled(edited != nil)
        }
        // Somebody else may delete the one that is being changed. Everything else would stay disabled.
        .onChange(of: talks.joined().contains { $0.id == edited }) { _, isThere in if !isThere { edited = nil } }
    }

    private func status(of said: Said) -> CommentStatus {
        guard said.id == edited else { return said.status }
        return .editing($words, earlier: said.earlier, send: saveEdit) { edited = nil }
    }

    private func asks(about said: Said) -> Binding<Bool> {
        Binding { asked == said.id } set: { if !$0 { asked = nil } }
    }

    /// With the first one the whole thread goes.
    private func delete(_ said: Said) {
        guard let talk = talks.firstIndex(where: { talk in talk.contains { $0.id == said.id } }) else { return }
        if talks[talk].first?.id == said.id {
            talks.remove(at: talk)
        } else {
            talks[talk].removeAll { $0.id == said.id }
        }
    }

    /// The keyboard opens when a comment that is there already begins to be changed.
    private func beginEditing(_ said: Said) {
        guard isEditing, said.id == "2" else { return }
        isEditing = false
        edit(said)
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
        let draft = drafts[answered] ?? Draft(), said = Said.now(draft.text, photos: draft.photos)
        withAnimation {
            if let talk = talks.firstIndex(where: { $0.first?.id == answered }) {
                talks[talk].append(said)
            } else {
                talks.append([said])
            }
        }
        drafts[answered] = nil
        answered = nil
        newest = said.id
    }
}
