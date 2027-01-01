import AppDesignSystem
import SwiftUI

/// The arrows in the first column of a split view, where iOS draws them only while the columns are one.
struct ArrowsInColumns: View {
    @State private var open: Int?

    var body: some View {
        NavigationSplitView {
            List(selection: $open) {
                NavigationLink(value: 1) { Label("只有iOS", systemImage: "shippingbox") }
                NavigationLink(value: 2) {
                    ItemRow("投影機", subtitle: "活動中心", tag: LoanStatus.onLoan.tag) {
                        Avatar(.symbol("videoprojector", hue: .purple), shape: .thing)
                    } details: {
                        Text("星期五晚上的星空講座要用，用完請放回東館櫃台，不要直接交給下一個人。")
                    }
                }
                NavigationLink(value: 3) {
                    ItemRow("歸還露營燈", subtitle: "東館櫃台", value: SampleData.time(9, 30), priority: .high) {
                        Avatar(.symbol("lamp.table", hue: .amber), shape: .thing)
                    } details: {
                        Text(SampleData.day(-3)).foregroundStyle(ColorToken.errorText)
                    }
                }
            }
            .navigationTitle("第一欄")
        } detail: {
            ContentUnavailableView { Text("未選取項目") }
        }
    }
}
