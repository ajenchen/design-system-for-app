import AppDesignSystem
import SwiftUI

enum AlertExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "problem": ProblemAlert()
        case "confirm": ConfirmFromButton()
        case "text-field": TextFieldAlert()
        default: MissingExample(id: id)
        }
    }
}

private struct ProblemAlert: View {
    @State private var isShown = true

    var body: some View {
        List(SampleData.onLoan("tripod") + SampleData.equipment.filter { $0.id != "tripod" }) { EquipmentRow(item: $0) }
            .alert("三腳架剛剛被借走了", isPresented: $isShown) {
                Button("看其他三腳架") {}
                Button("取消", role: .cancel) {}
            } message: {
                Text("你填的資料還在，換一件就能送出。")
            }
    }
}

private struct ConfirmFromButton: View {
    @State private var isShown = false

    var body: some View {
        NavigationStack {
            List {
                ItemHeader("三腳架", subtitle: "一次最多借7天") {
                    Avatar(.symbol("camera.aperture", hue: .indigo), shape: .thing, size: .header)
                } actions: {
                    Button("取件") {}.buttonStyle(.borderedProminent)
                }
                Section {
                    LabeledContent("狀態", value: "預約中")
                    LabeledContent("取件日", value: SampleData.day(4, .long))
                    LabeledContent("取件地點", value: "攝影棚")
                }
                Section {
                    Button(role: .destructive) { isShown = true } label: {
                        // As wide as the row, so that the question stands above the row and not at the words.
                        Text("取消預約").frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .confirmationDialog("要取消這筆預約嗎？", isPresented: $isShown, titleVisibility: .visible) {
                        Button("取消預約", role: .destructive) {}
                        Button("改日期") {}
                    }
                }
            }
            .navigationTitle("三腳架")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct TextFieldAlert: View {
    @State private var isShown = true
    @State private var password = ""

    var body: some View {
        List {
            Section("活動中心的文件") {
                ItemRow("場地合約", subtitle: SampleData.day(-6)) {
                    Avatar(.symbol("doc.text", hue: .indigo), shape: .thing)
                }
                ItemRow("器材清單", subtitle: SampleData.day(-18)) {
                    Avatar(.symbol("list.bullet", hue: .green), shape: .thing)
                }
            }
        }
        .alert("為「場地合約」輸入密碼", isPresented: $isShown) {
            SecureField("密碼", text: $password)
            Button("打開") {}.disabled(password.isEmpty)
            Button("取消", role: .cancel) {}
        } message: {
            Text("密碼寫在確認信裡。")
        }
    }
}
