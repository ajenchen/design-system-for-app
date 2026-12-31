import AppDesignSystem
import SwiftUI

enum PickerExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "rows", "menu": PickerRows()
        case "explained": PickerExplained()
        case "wheel": PickerWheel()
        case "optional": PickerOptional()
        default: MissingExample(id: id)
        }
    }
}

private struct Delivery: Identifiable {
    static let all = [
        Delivery(id: "counter", name: "到櫃台取件"),
        Delivery(id: "locker", name: "置物櫃"),
        Delivery(id: "class", name: "送到教室"),
    ]

    let id: String
    let name: String
}

private struct PickerRows: View {
    @State private var delivery = "locker"
    @State private var place = "library"

    var body: some View {
        Form {
            Picker("取件方式", selection: $delivery) {
                ForEach(Delivery.all) { Text($0.name).tag($0.id) }
            }
            .accessibilityIdentifier("delivery")
            Picker("取件地點", selection: $place) {
                ForEach(SampleData.places) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.navigationLink)
        }
    }
}

private struct PickerExplained: View {
    @State private var delivery = "locker"

    var body: some View {
        Form {
            Section {
                Picker("取件方式", selection: $delivery) {
                    ForEach(Delivery.all) { Text($0.name).tag($0.id) }
                }
            } footer: {
                Text("「到櫃台取件」要在開放時間內。「置物櫃」全天開放，保留24小時。「送到教室」在工作坊開始前30分鐘送達。")
            }
        }
    }
}

private struct PickerWheel: View {
    @State private var minutes = 45

    var body: some View {
        Form {
            Section {
                Picker("使用時間", selection: $minutes) {
                    ForEach(Array(stride(from: 15, through: 180, by: 15)), id: \.self) { Text("\($0)分鐘").tag($0) }
                }
                .pickerStyle(.wheel)
            } header: {
                Text("使用時間")
            } footer: {
                Text("攝影棚每次最多用3小時。")
            }
        }
    }
}

private struct PickerOptional: View {
    @State private var helper: Person.ID?

    var body: some View {
        Form {
            Section {
                Picker("協助人員", selection: $helper) {
                    Text("無").tag(Person.ID?.none)
                    ForEach(SampleData.people) { Text($0.name).tag(Optional($0.id)) }
                }
            } footer: {
                Text("沒有選的話，由當天值班的人協助。")
            }
        }
    }
}
