import AppDesignSystem
import SpecRecorder
import SwiftUI

enum SettingsExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "entry": SettingsSheet(isShown: false)
        case "entry-signed-out": SettingsSheet(account: nil, isShown: false)
        case "overview": SettingsSheet()
        case "signed-out": SettingsSheet(account: nil)
        case "longest": SettingsSheet(account: .longest, place: longestPlace)
        case "account": SettingsSheet(path: [.account])
        case "delete-account": SettingsSheet(path: [.account, .deletion])
        default: MissingExample(id: id)
        }
    }

    private static let longestPlace = Place(id: "annex", name: "東館後棟三樓多功能教室外面的櫃台", opens: 9, closes: 18)
}

private enum Page { case account, deletion, signIn, help, news, privacy }

private struct Account {
    var name = "許家禾"
    var email = "he@example.com"

    static let longest = Account(
        name: Volunteers.longest[0].name, email: "maximiliana.featherstonehaugh@members.example.com"
    )
}

private struct Choices {
    var addsToCalendar = true
    var remindsBeforeReturn = true
    var tellsAboutQueue = true
}

/// Opens from the button at the top of the first tab.
private struct SettingsSheet: View {
    var account: Account? = Account()
    @State var place = SampleData.places[0]
    @State var path: [Page] = []
    @State var isShown = true
    /// Here and not in the sheet, which forgets everything when it closes.
    @State private var choices = Choices()

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
                .toolbar { entry }
        }
        // Whoever opens the settings again starts with their first page.
        .sheet(isPresented: $isShown, onDismiss: { path = [] }) {
            NavigationStack(path: $path) {
                SettingsOverview(account: account, place: $place, choices: $choices)
                    // Each page says it too: one that is open from the start does not always hear it from the page before
                    // it, and then its large title lay on the first row.
                    .navigationDestination(for: Page.self) { next($0).navigationBarTitleDisplayMode(.inline) }
            }
            .specSurface()
        }
    }

    @ViewBuilder
    private func next(_ page: Page) -> some View {
        switch page {
        case .account: AccountPage(account: account ?? Account())
        case .deletion: DeletionPage()
        case .signIn: SignInPage()
        case .help: TextPage(title: "使用說明", text: "器材最多借14天，到期前一天會提醒你。")
        case .news: NewsPage()
        case .privacy: TextPage(title: "隱私權政策", text: "只保存借用需要的姓名、電子郵件和紀錄。")
        }
    }
}

private extension SettingsSheet {
    /// The picture of the person without glass, as in TestFlight. Nobody is signed in: the symbol, as in Health.
    @ToolbarContentBuilder var entry: some ToolbarContent {
        if let account {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isShown = true } label: {
                    Avatar(.image(SampleData.face(account.name), name: account.name), size: .bar, label: "個人檔案")
                }
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Button("個人檔案", systemImage: "person.fill") { isShown = true }
            }
        }
    }
}

private struct SettingsOverview: View {
    let account: Account?
    @Binding var place: Place
    @Binding var choices: Choices

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                if let account {
                    NavigationLink(value: Page.account) {
                        ItemRow(account.name, subtitle: account.email) {
                            Avatar(.image(SampleData.face(account.name), name: account.name))
                        }
                    }
                } else {
                    NavigationLink(value: Page.signIn) {
                        ItemRow("登入", subtitle: "借器材和報名工作坊時需要") { Avatar(.symbol("person")) }
                    }
                }
            }
            if account != nil {
                Section("借用") {
                    Picker("常用的取件地點", selection: $place) {
                        ForEach(places) { Text($0.name).tag($0) }
                    }
                    Toggle("把歸還日加入行事曆", isOn: $choices.addsToCalendar)
                }
                Section {
                    Toggle("歸還前提醒", isOn: $choices.remindsBeforeReturn)
                    Toggle("候補輪到我", isOn: $choices.tellsAboutQueue)
                    Button("前往「設定」") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                } header: {
                    Text("通知")
                } footer: {
                    Text("聲音和顯示方式在iOS的「設定」裡改。")
                }
            }
            Section("關於") {
                NavigationLink("使用說明", value: Page.help)
                NavigationLink("新功能", value: Page.news)
                NavigationLink("隱私權政策", value: Page.privacy)
                LabeledContent("版本", value: "2.4")
            }
        }
        .navigationTitle("設定")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close) { dismiss() }
            }
        }
    }

    private var places: [Place] {
        SampleData.places.contains(place) ? SampleData.places : SampleData.places + [place]
    }
}

private struct TextPage: View {
    let title: String
    let text: String

    var body: some View {
        Form { Text(text) }
            .navigationTitle(title)
    }
}

/// What the page after an update said, for everybody who wants to read it again.
private struct NewsPage: View {
    var body: some View {
        Form {
            ItemRow("候補", subtitle: "想借的被借走時先排隊，還回來就通知你。")
            ItemRow("多人一起借", subtitle: "把朋友加進同一筆借用，誰去還都可以。")
        }
        // The words are nowhere else, so none of them may be cut.
        .rows(.fromTop)
        .navigationTitle("新功能")
    }
}

/// Pushed, because the settings are a sheet already. All ways to sign in: SignIn.spec.md.
private struct SignInPage: View {
    var body: some View {
        WelcomePage("登入後才能借器材", message: "櫃台要知道是誰借走的，也才能在到期前提醒你。") {
            Button("使用電子郵件登入", systemImage: "envelope") {}
        }
    }
}

private struct AccountPage: View {
    let account: Account

    var body: some View {
        Form {
            Section {
                LabeledContent("姓名", value: account.name)
                LabeledContent("電子郵件", value: account.email)
            }
            Section {
                Button("登出") {}
            } footer: {
                Text("這台裝置上不會再收到提醒。借用紀錄還在，登入後就看得到。")
            }
            Section {
                NavigationLink("刪除帳號", value: Page.deletion)
            }
        }
        .navigationTitle("帳號")
    }
}

private struct DeletionPage: View {
    private let email = "he@example.com"
    @State private var asks = false

    var body: some View {
        Form {
            Section("會刪除") {
                Label("姓名、電子郵件和照片", systemImage: "person.crop.circle")
                Label("借用紀錄和評分", systemImage: "clock")
                Label("候補和提醒", systemImage: "bell")
            }
            Section {
                Label("你寫過的留言，名字會換成「已刪除的帳號」", systemImage: "text.bubble")
            } header: {
                Text("會留下")
            } footer: {
                Text("7天內刪除完成，完成時會寄信到\(email)。")
            }
            Section {
                Button(role: .destructive) { asks = true } label: {
                    // As wide as the row, so that the question stands above the row and not at the words.
                    Text("刪除帳號").frame(maxWidth: .infinity, alignment: .leading)
                }
                .confirmationDialog("要刪除帳號嗎？", isPresented: $asks, titleVisibility: .visible) {
                    Button("刪除帳號", role: .destructive) {}
                } message: {
                    Text("此動作無法還原。")
                }
            }
        }
        .navigationTitle("刪除帳號")
    }
}
