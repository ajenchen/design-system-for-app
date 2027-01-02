import AppDesignSystem
import ContactsUI
import SwiftUI

enum PeoplePickerExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "several": PickVolunteers(title: "負責的志工", chosen: ["cheng", "shi", "bo"])
        case "limit", "limit-searching": PickVolunteers(title: "借用保證人", chosen: ["he", "tang"], limit: 2)
        case "missing": PickVolunteers(title: "借用保證人", people: Array(Volunteers.all.dropLast()), chosen: ["you"])
        case "longest": PickVolunteers(title: "負責的志工", people: Volunteers.longest, chosen: ["max"])
        case "one": PickBorrower()
        case "in-form": FormWithPeople()
        // A whole page of iOS, with bars of its own: https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller
        case "ios": ContactsOfIOS().ignoresSafeArea()
        default: MissingExample(id: id)
        }
    }
}

/// People of the community centre, for the examples that need more than a few.
enum Volunteers {
    static let all = [
        person("cheng", "林以澄", "星空觀察社"),
        person("he", "許家禾", "週末木工班"),
        person("mu", "葉沐恩", "屋頂菜園"),
        person("tang", "唐語宸", "水電志工"),
        person("shi", "石承翰", "水電志工"),
        person("yun", "方雅雲", "值班櫃台"),
        person("ji", "江季恩", "已離開"),
        person("bo", "鍾柏宇", "週末木工班"),
        person("lan", "蕭若嵐", "攝影棚"),
        person("nuan", "溫予暖", "烘焙教室"),
        person("ke", "柯宜庭", "圖書室"),
        person("you", "游子晴", "急救講師"),
    ]

    /// 江季恩 has left. People still find the name, and cannot choose it.
    static let gone = "ji"

    /// People write their names themselves.
    static let longest = [
        person("max", "瑪克西米利安娜．費瑟斯通豪－康斯坦丁諾普魯", "週六上午的親子木工班、屋頂菜園和水電志工"),
        person("alex", "Alexandria Montgomery-Featherstonehaugh", "Saturday Woodworking and Rooftop Garden"),
        person("cheng", "林以澄", "星空觀察社"),
    ]

    private static func person(_ id: String, _ name: String, _ subtitle: String) -> PersonItem {
        PersonItem(id: id, name: name, subtitle: subtitle, image: SampleData.face(name))
    }

    static func find(_ ids: [String], in people: [PersonItem] = all) -> [PersonItem] {
        ids.compactMap { id in people.first { $0.id == id } }
    }
}

private struct PickVolunteers: View {
    let title: String
    let people: [PersonItem]
    let limit: Int?
    private let before: [PersonItem]

    @State private var chosen: [PersonItem]
    @State private var isShown = true

    init(title: String, people: [PersonItem] = Volunteers.all, chosen: [String], limit: Int? = nil) {
        self.title = title
        self.people = people
        self.limit = limit
        before = Volunteers.find(chosen, in: people + Volunteers.all)
        _chosen = State(initialValue: before)
    }

    var body: some View {
        List {}
            .sheet(isPresented: $isShown) {
                NavigationStack {
                    PeoplePicker(
                        people, selection: $chosen, suggestions: Volunteers.find(["cheng", "he"], in: people),
                        limit: limit, isEnabled: { $0.id != Volunteers.gone }
                    )
                    .navigationTitle(title)
                    .sheetCancelButton(hasChanges: chosen != before)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成", systemImage: "checkmark", role: .confirm) { isShown = false }
                        }
                    }
                }
                .specSurface()
            }
    }
}

private struct PickBorrower: View {
    @State private var borrower: PersonItem? = Volunteers.all[2]

    var body: some View {
        PeoplePicker(Volunteers.all, selection: $borrower, none: "無", isEnabled: { $0.id != Volunteers.gone })
    }
}

/// Only what iOS has: a row for each person, the minus of the edit mode, and a last row that adds, as in Contacts.
private struct FormWithPeople: View {
    @State private var name = "屋頂觀星"
    @State private var place = "屋頂菜園"
    @State private var kind = "講座"
    @State private var helpers = Volunteers.find(["he", "cheng", "mu"])
    @State private var isChoosing = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextFieldRow("活動", text: $name)
                    Picker("地點", selection: $place) {
                        ForEach(["屋頂菜園", "木工坊", "攝影棚"], id: \.self) { Text($0) }
                    }
                    Picker("種類", selection: $kind) {
                        ForEach(["講座", "實作", "參觀"], id: \.self) { Text($0) }
                    }
                }
                Section("一起籌備的人") {
                    ForEach(helpers) { person in
                        ItemRow(person.name) { Avatar(person.avatar) }
                    }
                    .onDelete { helpers.remove(atOffsets: $0) }
                    Button { isChoosing = true } label: {
                        Label {
                            Text("加入一起籌備的人")
                        } icon: {
                            Image(systemName: "plus.circle.fill").foregroundStyle(.white, .green)
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("新增活動")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $isChoosing) { HelpersPage(helpers: $helpers) }
    }
}

private struct HelpersPage: View {
    @Binding var helpers: [PersonItem]

    @Environment(\.dismiss) private var dismiss
    @State private var draft: [PersonItem]

    init(helpers: Binding<[PersonItem]>) {
        _helpers = helpers
        _draft = State(initialValue: helpers.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            PeoplePicker(Volunteers.all, selection: $draft, isEnabled: { $0.id != Volunteers.gone })
                .navigationTitle("一起籌備的人")
                .sheetCancelButton(hasChanges: draft != helpers)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成", systemImage: "checkmark", role: .confirm) {
                            helpers = draft
                            dismiss()
                        }
                    }
                }
        }
        .specSurface()
    }
}

/// The page of iOS where an app lets people choose several contacts. `PeoplePicker` follows it.
private struct ContactsOfIOS: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Presenter { Presenter() }

    func updateUIViewController(_ presenter: Presenter, context: Context) {}

    final class Presenter: UIViewController, CNContactPickerDelegate {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard presentedViewController == nil else { return }
            let picker = CNContactPickerViewController()
            picker.delegate = self
            picker.predicateForEnablingContact = NSPredicate(format: "emailAddresses.@count > 0")
            present(picker, animated: false)
        }

        /// With this method people can choose more than one.
        nonisolated func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {}
    }
}
