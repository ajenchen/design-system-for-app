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

private struct OwnActions: View {
    var body: some View {
        Button("編輯", systemImage: "pencil") {}
        Button("拷貝", systemImage: "document.on.document") {}
        Divider()
        Button("刪除", systemImage: "trash", role: .destructive) {}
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
    let text: AttributedString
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
                Comment(said.text, by: said.author, at: said.date) {
                    if said.author == he { OwnActions() } else { OtherActions() }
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
            Comment("改成星期四下午兩點集合。", by: he, at: ago(minutes: 95), status: .edited(earlier: earlier)) {
                OwnActions()
            }
            Comment("收到，我下午去確認。", by: mu, at: ago(minutes: 5)) { OtherActions() }
        }
    }

    private let earlier: [AttributedString] = ["改成星期三下午兩點集合。", "改成星期四中午集合。"]
}

private struct CommentMenu: View {
    var body: some View {
        List {
            Comment("投影機的線我放回活動中心了。", by: he, at: ago(minutes: 12)) {
                OwnActions()
            }
            Comment("收到，我下午去確認。", by: mu, at: ago(minutes: 5)) {
                OtherActions()
            }
        }
    }
}

private struct CommentStates: View {
    var body: some View {
        List {
            Section("改過") {
                Comment("改成星期四下午兩點集合。", by: he, at: ago(minutes: 95), status: .edited()) {
                    OwnActions()
                }
            }
            Section("傳送中") {
                Comment("我也去，順便拿之前借的梯子。", by: he, at: SampleData.today, status: .sending) {
                    OwnActions()
                }
            }
            Section("尚未送達") {
                Comment("那我負責開門。", by: he, at: SampleData.today, status: .failed(retry: {})) {
                    OwnActions()
                }
            }
        }
    }
}

private struct WritingComment: View {
    @State private var text = "樓梯的燈壞了一盞，我先拿補光燈頂著。\n星期五以前要換好，不然晚上搬器材很危險。"
    @State private var photos = ["lightbulb", "stairs"]

    var body: some View {
        List {
            Comment("星期五有人可以幫忙搬椅子嗎？大概二十張。", by: mu, at: ago(minutes: 50)) {
                OtherActions()
            }
            Comment("我可以，下班以後過去。", by: cheng, at: ago(minutes: 41)) {
                OtherActions()
            }
            Comment("椅子在西館櫃台後面的倉庫，鑰匙跟櫃台拿。", by: mu, at: ago(minutes: 38)) {
                OtherActions()
            }
            // More than fits on the page, so that something scrolls under the field.
            Comment("推車我借好了，一次可以放八張。", by: cheng, at: ago(minutes: 33)) { OtherActions() }
            Comment("那我們走後面的斜坡，不要走樓梯。", by: he, at: ago(minutes: 30)) { OwnActions() }
            Comment("後門六點會鎖，要先跟管理員說。", by: mu, at: ago(minutes: 27)) { OtherActions() }
            Comment("我去說，順便借延長線。", by: cheng, at: ago(minutes: 21)) { OtherActions() }
            Comment("椅子擺成四排，中間留走道。", by: mu, at: ago(minutes: 16)) { OtherActions() }
            Comment("好，我把位置畫在白板上。", by: he, at: ago(minutes: 8)) { OwnActions() }
        }
        .columnMargins()
        .scrollDismissesKeyboard(.interactively)
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text) {
                text = ""
                photos = []
            } buttons: {
                Button("加入照片", systemImage: "plus") {}
            } attachments: {
                ForEach(photos, id: \.self) { symbol in
                    AttachmentThumbnail(
                        symbol == "stairs" ? "樓梯" : "壞掉的燈", remove: { photos.removeAll { $0 == symbol } }
                    ) {
                        DrawnPhoto(symbol, symbol == "stairs" ? .amber : .yellow)
                            .aspectRatio(symbol == "stairs" ? 3 / 4 : 4 / 3, contentMode: .fit)
                    }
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

    var body: some View {
        List {
            Comment("星期六要準備什麼？", by: mu, at: ago(minutes: 15)) { OtherActions() }
        }
        .columnMargins()
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text) {
                text = ""
            } buttons: {
                Button("加入照片", systemImage: "plus") {}
            }
        }
    }
}

private struct Answering: View {
    var isEditing = false
    @State private var text = ""
    @State private var answered: String?
    @State private var words: String?

    private let thread = [
        Said(id: "1", author: cheng, date: ago(minutes: 26), text: "星期五我先去開門，還需要帶什麼嗎？"),
        Said(id: "2", author: he, date: ago(minutes: 18), text: "帶延長線，兩條。"),
    ]
    /// It has been changed once before.
    private let earlier: [AttributedString] = ["帶延長線。"]

    var body: some View {
        List {
            CommentThread(thread) { said in
                if said.author == he {
                    Comment(said.text, by: he, at: said.date, status: status) {
                        Button("編輯", systemImage: "pencil") { words = "帶延長線，兩條。" }
                    }
                } else {
                    Comment(said.text, by: said.author, at: said.date) {
                        Button("回覆", systemImage: "arrowshape.turn.up.left") { answered = said.id }
                    }
                    .disabled(words != nil)
                }
            }
            Comment("鑰匙在東館櫃台，找值班的人拿。", by: mu, at: ago(minutes: 9)) { OtherActions() }
                .disabled(words != nil)
        }
        .columnMargins()
        .replyThread(item: $answered) { _ in
            CommentThread(thread) { said in
                Comment(said.text, by: said.author, at: said.date, status: said.author == he ? status : .posted)
            }
        }
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: $text, isReply: answered != nil) {
                text = ""
                answered = nil
            } buttons: {
                Button("加入照片", systemImage: "plus") {}
            }
            .disabled(words != nil)
        }
        .onAppear { if isEditing { words = "帶延長線，兩條。" } }
    }

    private var status: CommentStatus {
        guard words != nil else { return .edited(earlier: earlier) }
        return .editing(
            Binding { words ?? "" } set: { words = $0 }, earlier: earlier, send: stop, cancel: stop
        )
    }

    private func stop() { words = nil }
}
