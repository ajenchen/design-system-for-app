import AppDesignSystem
import SwiftUI

enum LabeledContentExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "values": FieldValues()
        case "edit": FieldEditing()
        case "copy": FieldCopying()
        case "loading": FieldLoading()
        default: MissingExample(id: id)
        }
    }
}

private struct FieldValues: View {
    private let topics = ["木工", "照明", "週末工作坊", "親子", "新手", "自備手套", "雨天照常"]

    var body: some View {
        List {
            Section {
                LabeledContent("狀態", value: LoanStatus.onLoan.rawValue)
                LabeledContent("保管人", value: SampleData.people[0].name)
                LabeledContent("幫忙的人", value: SampleData.people.map(\.name).formatted(.list(type: .and)))
                LabeledContent("歸還日", value: "未設定")
            }
            Section("值很長") {
                LabeledContent("地址", value: "青葉市北區楓林路二段118巷24號東館一樓，請從側門進來")
                LabeledContent("主題", value: topics.formatted(.list(type: .and)))
            }
            Section("名稱前面有圖示") {
                LabeledContent {
                    Text("圖書室")
                } label: {
                    Label("取件地點", systemImage: "mappin.and.ellipse")
                }
                LabeledContent {
                    Text("7天")
                } label: {
                    Label("最長天數", systemImage: "calendar")
                }
            }
        }
    }
}

private struct FieldEditing: View {
    @State private var place = SampleData.places[0].id
    @State private var purpose = ""
    @State private var helpers = SampleData.people.map(\.item)

    var body: some View {
        List {
            Section("從幾個裡面選一個") { placePicker }
            Section("進下一頁改") {
                helpersLink
                NavigationLink {
                    PurposePage(purpose: $purpose)
                } label: {
                    LabeledContent("借用目的", value: purpose.isEmpty ? "未設定" : purpose)
                }
            }
            Section("只能看") {
                LabeledContent("最長天數", value: "7天")
            }
        }
    }

    private var placePicker: some View {
        Picker("取件地點", selection: $place) {
            ForEach(SampleData.places) { Text($0.name).tag($0.id) }
        }
    }

    private var helpersLink: some View {
        NavigationLink {
            PeoplePicker(Volunteers.all, selection: $helpers, isEnabled: { $0.id != Volunteers.gone })
                .navigationTitle("幫忙的人")
        } label: {
            LabeledContent(
                "幫忙的人", value: helpers.isEmpty ? "未設定" : helpers.map(\.name).formatted(.list(type: .and))
            )
        }
    }
}

/// Opened only to write, so the cursor is there at once.
private struct PurposePage: View {
    @Binding var purpose: String

    @FocusState private var isWriting: Bool

    var body: some View {
        Form {
            TextField("為什麼要借", text: $purpose, axis: .vertical)
                .accessibilityLabel("為什麼要借")
                .focused($isWriting)
                .staysInSight()
        }
        .navigationTitle("借用目的")
        .task { isWriting = true }
    }
}

private struct FieldCopying: View {
    var body: some View {
        List {
            Section {
                LabeledContent("取件代碼") {
                    Text("K3-0415").textSelection(.enabled)
                }
                LabeledContent("地址") {
                    Text("青葉市楓林路二段24號").textSelection(.enabled)
                }
            } footer: {
                Text("長按就能拷貝。")
            }
            Section {
                LabeledContent("電話") {
                    Link("02-5550-0142", destination: URL(string: "tel:0255500142")!)
                }
                LabeledContent("網站") {
                    Link("center.example", destination: URL(string: "https://center.example")!)
                }
            }
        }
    }
}

private struct FieldLoading: View {
    var body: some View {
        List {
            LabeledContent("取件地點", value: "東館櫃台")
            LabeledContent("現在排隊的人數") { ProgressView() }
        }
    }
}
