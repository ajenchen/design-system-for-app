import AppDesignSystem
import CoreLocationUI
import SpecRecorder
import SwiftUI

enum PermissionRequestExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "explain": ExplainNotifications()
        case "in-context": NearestPlace()
        case "refused-screen": CameraRefused()
        case "refused-part": NotificationsRefused()
        default: MissingExample(id: id)
        }
    }
}

private struct ExplainNotifications: View {
    @State private var isShown = true
    @State private var reminds = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("歸還前提醒", isOn: $reminds)
                } footer: {
                    Text("到期前一天早上通知一次。")
                }
            }
            .navigationTitle("提醒")
        }
        .sheet(isPresented: $isShown) {
            WelcomePage(
                "快到期時通知你", message: "到期前一天\(SampleData.time(9))通知一次，還來得及安排或延長。",
                picture: SampleNotification()
            ) {
                // iOS asks once, so the real app opens the sheet only while `notificationSettings()` says
                // `.notDetermined`. Here it calls `requestAuthorization` and closes the sheet.
                Button("繼續") { isShown = false }
            }
            .interactiveDismissDisabled()
            .specSurface()
        }
    }
}

/// The picture of the page: what people get, drawn like the notifications of iOS.
private struct SampleNotification: View {
    private let item = SampleData.equipment[0]

    var body: some View {
        ZStack {
            Color(.systemGray4)
            GroupBox {
                ItemRow("\(item.name)明天到期", subtitle: "\(item.place.name)開到\(SampleData.time(item.place.closes))") {
                    Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                }
            }
            .backgroundStyle(Color(.systemBackground))
            .padding()
        }
        // A picture has one size, whatever the text around it does.
        .dynamicTypeSize(.large)
    }
}

private struct NearestPlace: View {
    @State private var chosen = SampleData.places[0].id

    var body: some View {
        List {
            Section {
                LocationButton(.currentLocation) {}
                    // Without it the button has the blue of iOS. 使用者：主色
                    .tint(.accentColor)
                    // Without it the words keep one size, whatever somebody has set.
                    .font(.body)
                    .labelStyle(.titleAndIcon)
                    .symbolVariant(.fill)
            } footer: {
                Text("按了才看一次你在哪裡，用來把近的櫃台排在前面，不會存下來。")
            }
            Picker("取件地點", selection: $chosen) {
                ForEach(SampleData.places) { Text($0.name).tag($0.id) }
            }
        }
    }
}

/// Nothing works without the permission: the reason takes the whole screen, and there is another way.
private struct CameraRefused: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Color.clear
                .contentState(.noPermission("沒有相機權限", description: "到「設定」允許相機，就能拍下損壞的地方。")) {
                    Button("前往「設定」") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    Button("改從照片挑選") {}
                }
                .navigationTitle("拍照")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) {}
                    }
                }
        }
    }
}

/// Only a part does not work: as in the page of Calendar in Settings while Siri is off (`values-settings-app-2`).
private struct NotificationsRefused: View {
    @State private var addsToCalendar = true

    var body: some View {
        Form {
            Section {
                Group {
                    Toggle(isOn: .constant(true)) {
                        Text("歸還前提醒")
                        Text("到期前一天\(SampleData.time(9))")
                    }
                    Toggle("候補輪到我", isOn: .constant(true))
                }
                .disabled(true)
            } header: {
                Text("提醒")
            } footer: {
                Text(note)
            }
            Section("行事曆") {
                Toggle("把歸還日加入行事曆", isOn: $addsToCalendar)
            }
        }
    }

    private var note: AttributedString {
        var link = AttributedString(localized: "前往「設定」")
        link.link = URL(string: UIApplication.openNotificationSettingsURLString)
        return AttributedString(localized: "請允許通知，才會收到這些提醒。") + link
    }
}
