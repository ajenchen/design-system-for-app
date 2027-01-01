import AuthenticationServices
import SwiftUI

private struct EquipmentNames: View {
    var query = ""

    var body: some View {
        List(SampleData.equipment.filter { query.isEmpty || $0.name.localizedStandardContains(query) }) { item in
            Text(item.name)
        }
    }
}

struct ScopesInColumn: View {
    private static let scopes = ["全部", "可借用", "借出中", "維修中"]

    @Environment(\.isOurs) private var isOurs
    @State private var query = ""
    @State private var isSearching = false
    @State private var scope = "全部"

    var body: some View {
        NavigationSplitView {
            if isOurs { withSegments } else { withScopes }
        } detail: {
            ContentUnavailableView { Text("未選取器材") }
        }
        .opensSearch($isSearching)
    }

    private var withScopes: some View {
        list.searchScopes($scope, activation: .onSearchPresentation) {
            ForEach(Self.scopes, id: \.self) { Text($0).tag($0) }
        }
    }

    private var withSegments: some View {
        Ours.segmentedBar(list, isPresented: isSearching, Picker("範圍", selection: $scope) {
            ForEach(Self.scopes, id: \.self) { Text($0).tag($0) }
        })
    }

    private var list: some View {
        EquipmentNames(query: query)
            .navigationTitle("器材")
            .searchable(text: $query, isPresented: $isSearching, prompt: "搜尋器材")
    }
}

private extension View {
    /// A field that is not on the screen yet cannot be opened.
    func opensSearch(_ isSearching: Binding<Bool>) -> some View {
        task {
            try? await Task.sleep(for: .milliseconds(100))
            isSearching.wrappedValue = true
        }
    }
}

struct AccessoryOfTabs: View {
    @Environment(\.isOurs) private var isOurs

    var body: some View {
        TabView {
            Tab("器材", systemImage: "shippingbox") {
                NavigationStack { EquipmentNames().navigationTitle("器材") }
            }
            Tab("我的借用", systemImage: "clock") {
                NavigationStack { EquipmentNames().navigationTitle("我的借用") }
            }
        }
        .tabViewBottomAccessory {
            let guide = Label("語音導覽：認識月球", systemImage: "headphones")
            if isOurs {
                guide.dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityShowsLargeContentViewer()
            } else {
                guide
            }
        }
    }
}

/// `testAppleButtonInDark` opens it in light and turns the phone dark. The recorder decides about the look of a window,
/// so the walk first taps the button that leaves this to the phone, as in every app.
struct AppleButtonInDark: View {
    @Environment(\.isOurs) private var isOurs
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack {
            if isOurs { appleButton.id(colorScheme) } else { appleButton }
            Button("深淺色照手機的") { followPhone() }
        }
        .padding()
    }

    private var appleButton: some View {
        SignInWithAppleButton(.signIn) { _ in } onCompletion: { _ in }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 50)
    }

    private func followPhone() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
            for window in scene.windows { window.overrideUserInterfaceStyle = .unspecified }
        }
    }
}
