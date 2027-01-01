import AppDesignSystem
import SpecRecorder
import SwiftUI

enum TextEditorExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "in-form": TextInForm()
        case "limit": TextWithLimit()
        case "sheet": TextInSheet()
        case "two-fields": TwoFields()
        default: MissingExample(id: id)
        }
    }
}

private struct TextInForm: View {
    @State private var name = "做一張小板凳"
    @State private var about = "用一塊松木板，從量尺寸、鋸切到上油，兩個小時做完一張可以帶回家的板凳。\n請穿不怕弄髒的衣服，工具由木工坊準備。\n當天有兩位講師在旁邊。"
    @State private var note = ""

    var body: some View {
        Form {
            Section {
                TextField("活動名稱", text: $name).accessibilityLabel("活動名稱")
            }
            Section {
                TextField("說明", text: $about, axis: .vertical).accessibilityLabel("說明").staysInSight()
            } footer: {
                Text("寫會做什麼、要帶什麼。")
            }
            Section {
                TextField("給櫃台的備註", text: $note, axis: .vertical)
                    .accessibilityLabel("給櫃台的備註")
                    .staysInSight()
            } footer: {
                Text("例如需要輪椅坡道。")
            }
        }
    }
}

private struct TextWithLimit: View {
    private static let limit = 40

    @State private var text = "沿著河堤走到舊碼頭，一路上認識水鳥和潮間帶的植物，回程在圖書室喝茶，看今天拍到的照片。"

    var body: some View {
        Form {
            Section {
                TextField("一句話介紹", text: $text, axis: .vertical)
                    .accessibilityLabel("一句話介紹")
                    .staysInSight()
                    .fieldError(tooMany > 0 ? "介紹太長，請刪掉\(tooMany)個字元。" : nil)
            } footer: {
                Text("會印在門口的海報上。")
            }
        }
    }

    private var tooMany: Int { text.count - Self.limit }
}

private struct TextInSheet: View {
    @State private var story = "第一次用手鋸，才知道原來要讓鋸子自己走。"
    @State private var isShown = true

    var body: some View {
        NavigationStack {
            Form {
                Text(story)
                Button("編輯活動心得") { isShown = true }
            }
            .navigationTitle("活動回顧")
        }
        .sheet(isPresented: $isShown) {
            StorySheet(saved: $story).specSurface()
        }
    }
}

private struct StorySheet: View {
    @Binding var saved: String

    @State private var text: String
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(saved: Binding<String>) {
        _saved = saved
        _text = State(initialValue: saved.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("活動心得", text: $text, axis: .vertical)
                        .accessibilityLabel("活動心得")
                        .focused($isFocused)
                        .staysInSight()
                } footer: {
                    Text("寫今天學到什麼、想謝謝誰。")
                }
            }
            .navigationTitle("活動心得")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: text != saved)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", systemImage: "checkmark", role: .confirm) {
                        saved = text
                        dismiss()
                    }
                    .disabled(text.isEmpty)
                }
            }
            .task { isFocused = true }
        }
    }
}

/// Nobody sees both at once while the keyboard is there.
private struct TwoFields: View {
    @State private var name = "做一張小板凳"
    @State private var about = AttributedString()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                NameField("活動名稱", text: $name).font(.title2.bold())
                Color.clear.frame(height: 450)
                RichTextEditor("說明", text: $about)
                Text("寫會做什麼、要帶什麼。")
            }
            .padding()
        }
    }
}
