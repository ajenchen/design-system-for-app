import AppDesignSystem
import SwiftUI

enum TabBarExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "sidebar": Sidebar()
        case "search": SearchTab()
        case "search-at-once": SearchAtOnce()
        case "accessory": Accessory()
        case "accessory-sizes": AccessoryAtSizes()
        default: MissingExample(id: id)
        }
    }
}

private struct Sidebar: View {
    @State private var customization = TabViewCustomization()
    /// It should have been back yesterday.
    private let loans = SampleData.equipment.filter { $0.status == .onLoan }.map { item in
        var late = item
        late.dueDate = Calendar.current.date(byAdding: .day, value: -1, to: SampleData.today)
        return late
    }

    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                Screen("器材") { EquipmentList() }
            }
            .customizationID("equipment")
            Tab("我的借用", systemImage: "clock") {
                Screen("我的借用") { LoanList(items: loans) }
            }
            .customizationID("loans")
            .badge(loans.filter(\.isOverdue).count)
            TabSection("課程") {
                ForEach(Course.all) { course in
                    Tab(course.topic, systemImage: course.symbol) {
                        Screen(course.topic) { CourseList(courses: [course]) }
                    }
                    .customizationID("courses.\(course.id)")
                }
            }
            .customizationID("courses")
        }
        // “The sidebarAdaptable style supports declaring a secondary tab hierarchy by grouping tabs with a TabSection”:
        // https://developer.apple.com/documentation/swiftui/tabview
        .tabViewStyle(.sidebarAdaptable)
        .defaultAdaptableTabBarPlacement(.sidebar)
        .tabViewCustomization($customization)
    }
}

private struct SearchTab: View {
    @State private var query = ""

    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                Screen("器材") { EquipmentList() }
            }
            Tab("課程", systemImage: "book") {
                Screen("課程") { CourseList(courses: Course.all) }
            }
            Tab(role: .search) {
                NavigationStack {
                    SearchOfApp(query: $query)
                        // Without a place iOS shows no field on iPhone: testSearchTabNeedsAPlaceForItsField.
                        .searchable(
                            text: $query, placement: .navigationBarDrawer(displayMode: .always),
                            prompt: "器材、課程、場地"
                        )
                }
            }
        }
    }
}

/// A tap on the tab is the start of a search, and its end leads back to the tab before.
private struct SearchAtOnce: View {
    @State private var query = ""

    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                Screen("器材") { EquipmentList() }
            }
            Tab("課程", systemImage: "book") {
                Screen("課程") { CourseList(courses: Course.all) }
            }
            Tab(role: .search) {
                NavigationStack { SearchOfApp(query: $query) }
            }
        }
        .searchable(text: $query, prompt: "器材、課程、場地")
        .tabViewSearchActivation(.searchTabSelection)
    }
}

/// What people often look for, and what was found as soon as there is a word.
private struct SearchOfApp: View {
    @Binding var query: String

    /// The keyboard leaves a space behind a word that it completes.
    private var words: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var items: [Equipment] { SampleData.equipment.filter { has($0.name) || has($0.place.name) } }
    private var courses: [Course] { Course.all.filter { has($0.name) || has($0.topic) } }

    var body: some View {
        List {
            if words.isEmpty {
                Section("常找的") {
                    ForEach(["三腳架", "望遠鏡", "木工", "星空"], id: \.self) { word in
                        Button(word, systemImage: "magnifyingglass") { query = word }
                    }
                }
            } else {
                if !items.isEmpty { Section("器材") { EquipmentList(items: items) } }
                if !courses.isEmpty { Section("課程") { CourseList(courses: courses) } }
            }
        }
        .contentState(words.isEmpty || !items.isEmpty || !courses.isEmpty ? .ready : .noSearchResults(words))
        .saysHowManyFound(items.map(\.id) + courses.map(\.id), isSearching: !words.isEmpty)
        .navigationTitle("搜尋")
    }

    private func has(_ text: String) -> Bool { text.localizedStandardContains(words) }
}

private struct Accessory: View {
    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                Screen("器材") { EquipmentList() }
            }
            Tab("課程", systemImage: "book") {
                Screen("課程") { CourseList(courses: Course.all) }
            }
            Tab("我的借用", systemImage: "clock") {
                Screen("我的借用") { LoanList() }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory { AudioGuide() }
    }
}

/// The same page with one size of text after the other, as the settings of the phone change it.
/// `testWordsOfAccessoryGrow` opens it.
private struct AccessoryAtSizes: View {
    private static let sizes: [UIContentSizeCategory] = [
        .extraLarge, .extraExtraLarge, .extraExtraExtraLarge, .accessibilityMedium,
    ]

    @State private var step = 0

    var body: some View {
        Accessory().overlay(alignment: .trailing) {
            Button("下一個字級") {
                let size = Self.sizes[step % Self.sizes.count]
                for scene in UIApplication.shared.connectedScenes {
                    (scene as? UIWindowScene)?.traitOverrides.preferredContentSizeCategory = size
                }
                step += 1
            }
        }
    }
}

/// The audio guide that goes on while people look at something else.
private struct AudioGuide: View {
    @State private var isPlaying = true

    private var name: String { isPlaying ? "暫停" : "播放" }
    private var symbol: String { isPlaying ? "pause.fill" : "play.fill" }

    var body: some View {
        HStack {
            Text("語音導覽：認識月球")
                .lineLimit(1)
                .accessibilityShowsLargeContentViewer()
            Spacer()
            Button(name, systemImage: symbol) { isPlaying.toggle() }
                .labelStyle(.iconOnly)
                .touchTarget()
                .accessibilityShowsLargeContentViewer { Label(name, systemImage: symbol) }
        }
        // iOS does not make the accessory higher, so larger words would be cut off. From the next size on, iOS shows
        // the words and the button large while somebody holds them.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal)
    }
}

private struct Screen<Rows: View>: View {
    let title: String
    let rows: Rows

    init(_ title: String, @ViewBuilder rows: () -> Rows) {
        self.title = title
        self.rows = rows()
    }

    var body: some View {
        NavigationStack {
            List { rows }
                .navigationTitle(title)
        }
    }
}

private struct EquipmentList: View {
    var items = SampleData.equipment

    var body: some View {
        ForEach(items) { EquipmentRow(item: $0) }
    }
}

private struct LoanList: View {
    var items = SampleData.equipment.filter { $0.status == .onLoan }

    var body: some View {
        ForEach(items) { item in
            let day = item.dueDate?.dayText(.numeric, today: SampleData.today)
            ItemRow(item.name, subtitle: day.map { $0 + (item.isOverdue ? "到期" : "歸還") }) {
                Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
            }
        }
    }
}

private extension Equipment {
    var isOverdue: Bool { dueDate.map { $0 < Calendar.current.startOfDay(for: SampleData.today) } ?? false }
}

private struct Course: Identifiable {
    let id: String
    let topic: String
    let name: String
    let time: String
    let symbol: String
    let hue: Hue

    static let all = [
        Course(
            id: "stars", topic: "星空", name: "認識春天的星座", time: "每週五\(SampleData.time(19))", symbol: "moon.stars",
            hue: .indigo
        ),
        Course(
            id: "wood", topic: "木工", name: "做一張小板凳", time: "週六\(SampleData.time(10))", symbol: "hammer", hue: .orange
        ),
        Course(id: "garden", topic: "園藝", name: "陽台種香草", time: "週日\(SampleData.time(9))", symbol: "leaf", hue: .green),
    ]
}

private struct CourseList: View {
    let courses: [Course]

    var body: some View {
        ForEach(courses) { course in
            ItemRow(course.name, subtitle: course.time) {
                Avatar(.symbol(course.symbol, hue: course.hue), shape: .thing)
            }
        }
    }
}
