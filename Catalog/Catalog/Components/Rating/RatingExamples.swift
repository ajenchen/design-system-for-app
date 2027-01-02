import AppDesignSystem
import StoreKit
import SwiftUI

enum RatingExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "rows": RatingRows()
        case "give", "taking-back": RatingGive()
        case "longest": RatingLongest()
        case "sheet": RatingSheet()
        case "ios": WindowOfSystem()
        default: MissingExample(id: id)
        }
    }
}

private struct RatingRows: View {
    private static let ratings = [4.7, 4.5, 3.8, 5, 2.2]

    var body: some View {
        List {
            Section("器材，大家的平均") {
                ForEach(Array(zip(SampleData.equipment, Self.ratings)), id: \.0.id) { item, rating in
                    ItemRow(item.name) {
                        Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                    } details: {
                        Rating(rating)
                    }
                }
            }
            Section("三腳架，每個人給的") {
                ForEach(Array(zip(SampleData.people, [5, 4])), id: \.0.id) { person, stars in
                    ItemRow(person.name) {
                        Avatar(person.item.avatar)
                    } details: {
                        Rating(stars)
                    }
                }
            }
        }
    }
}

private struct RatingGive: View {
    @State private var overall: Int? = 4
    @State private var condition: Int?
    @State private var service: Int? = 5

    var body: some View {
        Form {
            Section {
                Rating("器材狀況", value: $condition)
                Rating("整體滿意度", value: $overall)
            } header: {
                Text("三腳架")
            } footer: {
                Text("點一顆星給評分，再點別顆可以改，按住可以移除評分。")
            }
            Section {
                Rating("櫃台服務", value: $service)
                    .disabled(true)
            } footer: {
                Text("歸還14天之後就不能再改。")
            }
        }
    }
}

private struct RatingLongest: View {
    @State private var guidance: Int? = 3

    var body: some View {
        Form {
            Rating("器材旁邊的使用說明好不好懂，照著做的時候夠不夠清楚？", value: $guidance)
        }
        .rows(.fromTop)
    }
}

private struct RatingSheet: View {
    @State private var isShown = true
    @State private var stars: Int? = 4
    @State private var comment = ""

    var body: some View {
        NavigationStack {
            List(SampleData.equipment.prefix(4)) { EquipmentRow(item: $0) }
                .navigationTitle("借用紀錄")
        }
        .sheet(isPresented: $isShown) {
            NavigationStack {
                Form {
                    Section {
                        Rating("這次借用如何？", value: $stars)
                    }
                    Section("想補充的話") {
                        TextField("想補充的話", text: $comment, prompt: Text("選填"), axis: .vertical)
                            .accessibilityLabel("想補充的話")
                            .staysInSight()
                    }
                }
                .navigationTitle("評分")
                .navigationBarTitleDisplayMode(.inline)
                .sheetCancelButton(hasChanges: stars != 4 || !comment.isEmpty)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("送出", systemImage: "checkmark", role: .confirm) { isShown = false }
                            .disabled(stars == nil)
                    }
                }
            }
            .specSurface()
        }
    }
}

/// The window in which iOS asks for a rating of the app. Outside of the App Store it comes every time.
private struct WindowOfSystem: View {
    @Environment(\.requestReview) private var requestReview
    @State private var isOpen = false

    var body: some View {
        List {
            Text(isOpen ? "視窗打開了" : "正在打開視窗")
        }
        .task {
            try? await Task.sleep(for: .seconds(1))
            requestReview()
            // Another process draws it, and nothing tells when it is there. On a busy Mac four seconds were too short: the
            // picture was empty, and the window then stood over the next screen.
            try? await Task.sleep(for: .seconds(15))
            isOpen = true
        }
    }
}
