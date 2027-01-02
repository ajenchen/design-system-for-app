import AppDesignSystem
import SwiftUI

enum ToggleExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "settings": ToggleSettings()
        case "dependent": ToggleDependent()
        case "checkmarks": ToggleCheckmarks()
        default: MissingExample(id: id)
        }
    }
}

private struct ToggleSettings: View {
    @State private var pickup = true
    @State private var due = true
    @State private var newItems = false
    @State private var mail = false

    var body: some View {
        Form {
            Section("通知") {
                Toggle("取件提醒", isOn: $pickup)
                Toggle("新器材上架", isOn: $newItems)
            }
            Section {
                Toggle("歸還前提醒", isOn: $due)
            } footer: {
                Text("到期前一天\(SampleData.time(9))通知一次。")
            }
            Section {
                Toggle("寄送月報", isOn: $mail)
                    .disabled(true)
            } footer: {
                Text("先在「帳號」填寫電子郵件，才能開啟月報。")
            }
        }
    }
}

private struct ToggleDependent: View {
    @State private var reminds = true
    @State private var days = 1
    @State private var sound = true
    @State private var shares = false
    @State private var membersExtend = true

    var body: some View {
        Form {
            Section {
                Toggle("歸還前提醒", isOn: $reminds.animation())
                if reminds {
                    Picker("提前", selection: $days) {
                        ForEach(1...3, id: \.self) { Text("\($0)天").tag($0) }
                    }
                    Toggle("播放聲音", isOn: $sound)
                }
            } footer: {
                Text("關掉提醒，下面的設定會收起來。")
            }
            Section {
                Toggle("跟同組成員共用", isOn: $shares.animation())
                if shares {
                    Toggle("成員可以延長借用", isOn: $membersExtend)
                }
            } footer: {
                Text("開啟後，同組成員看得到這筆借用。")
            }
        }
    }
}

private struct ToggleCheckmarks: View {
    private static let days = ["星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"]

    @State private var chosen: Set = ["星期三", "星期六"]

    var body: some View {
        Form {
            Section("方便取件的日子") {
                ForEach(Self.days, id: \.self) { day in
                    Toggle(day, isOn: isChosen(day))
                }
                .toggleStyle(.checkmark)
            }
        }
    }

    private func isChosen(_ day: String) -> Binding<Bool> {
        Binding { chosen.contains(day) } set: { isOn in
            if isOn { chosen.insert(day) } else { chosen.remove(day) }
        }
    }
}
