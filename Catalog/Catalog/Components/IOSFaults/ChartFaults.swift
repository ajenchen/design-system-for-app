import Charts
import SwiftUI

/// A chart to which nobody gives a height.
struct ChartWithoutHeight: View {
    @Environment(\.isOurs) private var isOurs
    private let counts = [42, 38, 51, 47, 66, 93, 71]

    var body: some View {
        List {
            Section("借出的器材") {
                Chart(Array(counts.enumerated()), id: \.offset) { day, count in
                    BarMark(x: .value("日", "\(day + 1)"), y: .value("借出", count))
                }
                // Ours is the height that the examples of Chart have. Without it iOS decides.
                .frame(height: isOurs ? .chartToRead : nil)
            }
        }
    }
}
