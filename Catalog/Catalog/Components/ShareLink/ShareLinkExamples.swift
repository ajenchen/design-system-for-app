import AppDesignSystem
import SwiftUI

enum ShareLinkExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "toolbar": SharedWorkshop()
        case "sheet": SharedWorkshop(sharesPhoto: true)
        case "menu": SharedEquipment()
        default: MissingExample(id: id)
        }
    }
}

private struct SharedWorkshop: View {
    var sharesPhoto = false

    private let link = URL(string: "https://example.com/workshops/stars")!

    var body: some View {
        NavigationStack {
            List {
                ItemHeader("認識春天的星座", subtitle: "星空觀察社") {
                    Avatar(.url(Painting.stars.file(), name: Painting.stars.description), shape: .thing, size: .header)
                }
                Section {
                    LabeledContent("時間", value: "每週五\(SampleData.time(19))")
                    LabeledContent("地點", value: "圖書室")
                    LabeledContent("名額", value: "還有6個")
                }
            }
            .navigationTitle("認識春天的星座")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem {
                    if sharesPhoto {
                        ShareLink(
                            item: Painting.stars.image(),
                            preview: SharePreview("認識春天的星座", image: Painting.stars.image())
                        )
                    } else {
                        ShareLink(item: link, message: Text("週五晚上一起去看星星？"))
                    }
                }
            }
        }
    }
}

private struct SharedEquipment: View {
    var body: some View {
        List(SampleData.equipment) { item in
            EquipmentRow(item: item)
                .contextMenu {
                    Button("借用", systemImage: "calendar.badge.plus") {}
                    ShareLink(item: URL(string: "https://example.com/equipment/\(item.id)")!)
                }
        }
    }
}
