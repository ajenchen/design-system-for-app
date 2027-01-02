import AppDesignSystem
import SpecRecorder
import SwiftUI

enum NoticeExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "limit": LoanLimit()
        case "kinds": NoticeKinds()
        case "longest": LongestNotice()
        default: MissingExample(id: id)
        }
    }
}

private struct LoanLimit: View {
    var body: some View {
        List {
            Section {
                Notice("借用上限", state: "已達3件", message: "先歸還一件才能再借。") {
                    Button("看借用中的器材") {}
                }
            }
            Section("可借用") {
                ForEach(SampleData.equipment.filter { $0.status == .available }) { EquipmentRow(item: $0) }
            }
        }
    }
}

private struct NoticeKinds: View {
    var body: some View {
        List {
            Section {
                Notice("借用申請", state: "等櫃台核准", message: "通常一天內會有結果，到時通知你。")
            }
            Section {
                Notice("已達借用上限", message: "每個人最多同時借3件，先歸還一件才能再借。") {
                    Button("看借用中的器材") {}
                }
            }
            Section {
                Notice(
                    "借用紀錄", state: "尚未同步", message: "從昨天開始的借用還沒存到伺服器。",
                    retry: { try? await Task.sleep(for: .seconds(5)) }
                )
            }
            Section {
                LabeledContent("三腳架", value: "星期日到期")
            } footer: {
                Text("攝影棚星期日休館，可以星期一再還。")
            }
        }
    }
}

private struct LongestNotice: View {
    var body: some View {
        List {
            Section {
                Notice(
                    "天文望遠鏡和三腳架已經逾期12天，暫時不能借用其他器材",
                    state: "暫停借用",
                    message: """
                        下一位預約的人從\(SampleData.day(-12, .long))等到現在。請在開放時間拿到取件的地方歸還，櫃台檢查過沒有損壞，\
                        當天就恢復借用；沒辦法親自來，也可以請同住的人帶你的借用證來還。
                        """
                ) {
                    Button("打電話給取件地點，告訴櫃台這個星期六晚上以前會拿去歸還") {}
                }
            }
            Section("借用中") {
                ForEach(SampleData.onLoan("telescope", "tripod")) { item in
                    ItemRow(item.name, tag: Tag("逾期", hue: .red)) {
                        Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                    }
                }
            }
        }
    }
}
