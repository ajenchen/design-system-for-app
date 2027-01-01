import SwiftUI

/// The first row has the size of text of the phone, the others one of their own, with one of the longest dates.
struct CompactDates: View {
    @Environment(\.isOurs) private var isOurs
    @State private var pickup = SampleData.today

    var body: some View {
        Form {
            Section("手機設定的字級") {
                if isOurs {
                    Ours.datePicker("取件日", $pickup)
                } else {
                    DatePicker("取件日", selection: $pickup, displayedComponents: .date)
                }
            }
            Section("輔助使用的五種字級") {
                DatesInSizes()
            }
        }
    }
}

private struct DatesInSizes: View {
    private static let sizes: [(name: String, size: DynamicTypeSize)] = [
        ("輔助一", .accessibility1), ("輔助二", .accessibility2), ("輔助三", .accessibility3), ("輔助四", .accessibility4),
        ("輔助五", .accessibility5),
    ]

    @Environment(\.isOurs) private var isOurs
    @State private var date = Calendar.current.date(from: DateComponents(year: 2027, month: 12, day: 28))
        ?? SampleData.today

    var body: some View {
        // A row whose size is not the one of the phone keeps the font of the list until it names one.
        ForEach(Self.sizes, id: \.name) { row($0.name).font(.body).dynamicTypeSize($0.size) }
    }

    @ViewBuilder private func row(_ name: String) -> some View {
        if isOurs {
            Ours.datePicker(name, $date)
        } else {
            DatePicker(name, selection: $date, displayedComponents: .date)
        }
    }
}

/// The app is gone as soon as the button is tapped. A picture cannot show that, `IOSFaultTests` does.
struct SliderWithBounds: View {
    @State private var age = 6.0
    @State private var hasBounds = false

    var body: some View {
        Form {
            Section("年齡") {
                if hasBounds {
                    Slider(value: $age, in: 3...18, step: 1, enabledBounds: 3...12) {
                        Text("年齡")
                    } tick: {
                        SliderTick($0)
                    }
                } else {
                    Slider(value: $age, in: 3...18, step: 1) { Text("年齡") }
                }
            }
            Button("只能選到12歲") { hasBounds = true }
        }
    }
}

struct DisabledMenu: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        List {
            Section("停用的選單") { menu.disabled(true) }
            Section("停用的按鈕") { button.disabled(true) }
            Section("停用的是外面那一組") {
                Group {
                    button
                    Button("加入照片") {}.accessibilityIdentifier("words-only")
                }
                .disabled(true)
            }
            Section("兩顆，圖示不一樣寬") {
                pale(button)
                pale(Button("加入檔案", systemImage: "doc.badge.plus") {})
            }
            Section("可以按的選單") { menu }
        }
    }

    /// iOS's own style fades both too, but keeps no column for the symbols.
    @ViewBuilder private func pale(_ button: some View) -> some View {
        let button = button.disabled(true)
        if isOurs { button.labelStyle(.fadesWhenDisabled) } else { button.labelStyle(.titleAndIcon) }
    }

    @ViewBuilder private var menu: some View {
        let menu = Menu("加入照片", systemImage: "photo.badge.plus") { Button("拍照") {} }
        if isOurs { menu.labelStyle(.fadesWhenDisabled) } else { menu }
    }

    @ViewBuilder private var button: some View {
        let button = Button("加入照片", systemImage: "photo.badge.plus") {}
        if isOurs { button.labelStyle(.fadesWhenDisabled) } else { button }
    }
}

/// Nothing to see: the tree of the recording says what VoiceOver gets.
struct FieldWithoutName: View {
    @State private var address = "he@example.com"

    var body: some View {
        Form {
            Section("只有輸入框") {
                TextField("電子郵件", text: $address)
                TextField("備用的電子郵件", text: $address, prompt: Text("選填"))
            }
            Section("前面有名稱的輸入框") {
                LabeledContent("電子郵件") {
                    TextField("電子郵件", text: $address)
                }
                LabeledContent("備用的電子郵件") {
                    TextField("備用的電子郵件", text: $address, prompt: Text("選填"))
                }
            }
        }
    }
}

struct NumberKeys: View {
    @State private var seats = 12
    @FocusState private var isWriting: Bool

    var body: some View {
        Form {
            LabeledContent("名額") {
                TextField("名額", value: $seats, format: .number)
                    .keyboardType(.numberPad)
                    .focused($isWriting)
            }
        }
        .task { isWriting = true }
    }
}

struct ItalicWords: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        List {
            Section("強調") {
                Text("The Night Sky").italic()
                Text("認識春天的星座").italic(!isOurs).bold(isOurs)
            }
            Section("沒有強調") {
                Text("The Night Sky")
                Text("認識春天的星座")
            }
        }
    }
}
