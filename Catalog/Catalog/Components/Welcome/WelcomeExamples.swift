import AppDesignSystem
import SpecRecorder
import SwiftUI

enum WelcomeExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "first-start": FirstStart()
        case "whats-new": WhatsNew()
        case "longest": Longest()
        default: MissingExample(id: id)
        }
    }
}

/// The first screen of the app. It is already there while the sheet is open, so nothing has to load afterwards.
private struct FirstScreen<Points: View>: View {
    let title: LocalizedStringResource
    var message: LocalizedStringResource?
    var button: LocalizedStringResource = "繼續"
    @ViewBuilder let points: Points

    @State private var isShown = true

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
        }
        .sheet(isPresented: $isShown) {
            WelcomePage(title, message: message) {
                points
            } action: {
                Button { isShown = false } label: { Text(button) }
            }
            .specSurface()
        }
    }
}

private struct FirstStart: View {
    var body: some View {
        FirstScreen(title: "歡迎使用「社區中心」") {
            WelcomePoint("先看哪裡借得到", systemImage: "shippingbox.fill", message: "七個櫃台的器材都在這裡，預約好再出門。")
            WelcomePoint("快到期會提醒你", systemImage: "bell.fill", message: "不用自己記日期，忙不過來也可以延長。")
            WelcomePoint("跟鄰居一起做東西", systemImage: "hammer.fill", message: "木工、園藝和觀星，第一次來也跟得上。")
        }
    }
}

private struct WhatsNew: View {
    var body: some View {
        FirstScreen(title: "「社區中心」的新功能", message: "這次更新的，都是大家最常問櫃台的事。") {
            WelcomePoint("每週消息", systemImage: "newspaper.fill", message: "這週有哪些工作坊、哪一個櫃台休息，打開就看得到。")
            WelcomePoint("候補", systemImage: "person.badge.clock.fill", message: "想借的被借走時先排隊，還回來就通知你。")
            WelcomePoint("多人一起借", systemImage: "person.2.fill", message: "把朋友加進同一筆借用，誰去還都可以。")
        }
    }
}

/// Every text as long as a translation or an app with much to say makes it, so that the page has to scroll. Every
/// point belongs to a category and has its colour, as in Reminders.
private struct Longest: View {
    var body: some View {
        FirstScreen(
            title: "歡迎使用「東館、圖書室與屋頂菜園聯合社區中心」的器材借用與工作坊報名",
            button: "看完了，帶我去看現在借得到的器材"
        ) {
            WelcomePoint(
                "出門以前先看清楚哪一個櫃台現在借得到", systemImage: "shippingbox.fill",
                message: "七個櫃台、三個樓層和屋頂菜園的器材都在這裡。預約好再出門，到了櫃台只要報名字，不用再填一次紙本表格，也不用帶證件影本。"
            )
            // A colour for each point, as in Reminders: `welcome-reminders`.
            .tint(Hue.deepOrange.subtleForeground.color)
            WelcomePoint(
                "快到期、櫃台臨時休息、器材要維修，都會先提醒你", systemImage: "bell.fill",
                message: "不用自己記日期。忙不過來時可以延長兩次，每次三天；後面已經有人預約時會先告訴你，讓你有時間安排。"
            )
            // A colour for each point, as in Reminders: `welcome-reminders`.
            .tint(Hue.indigo.subtleForeground.color)
            WelcomePoint(
                "跟鄰居一起做東西，第一次來也跟得上", systemImage: "hammer.fill",
                message: "木工、園藝、觀星和修理腳踏車，每個月有十二堂。材料和工具由中心準備，帶一件不怕髒的衣服就好，小朋友要有大人陪。"
            )
            // A colour for each point, as in Reminders: `welcome-reminders`.
            .tint(Hue.green.subtleForeground.color)
            WelcomePoint(
                "東西壞了直接回報，不用擔心要你賠", systemImage: "exclamationmark.bubble.fill",
                message: "拍一張照片、寫兩句話就可以。正常使用的損壞由中心修理，修好以後會通知你，也會通知下一位等著借的人。"
            )
            // A colour for each point, as in Reminders: `welcome-reminders`.
            .tint(Hue.magenta.subtleForeground.color)
        }
    }
}
