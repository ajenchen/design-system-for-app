import AppDesignSystem
import SpecRecorder
import SwiftUI

@main
struct CatalogApp: App {
    var body: some Scene {
        WindowGroup {
            // Trial: the same page without anything of the recorder around it.
            if let scene = ProcessInfo.processInfo.environment["TRIAL_SCENE"] {
                CatalogScene(scene).environment(\.today, SampleData.today)
            } else {
                RecordingStage { scene in
                    Group {
                        if let scene { CatalogScene(scene) } else { CatalogHome() }
                    }
                    .environment(\.today, SampleData.today)
                }
            }
        }
    }
}

/// One example of a component (`Tag/status`) or one product (`equipment-loan`).
struct CatalogScene: View {
    private let name: String

    init(_ name: String) {
        self.name = name
    }

    var body: some View {
        if let product = Products.view(name) {
            product
        } else if let (component, example) = Catalog.find(name) {
            if example.fullScreen == true {
                ExampleSets.view(component.component, example.id)
            } else {
                NavigationStack { ExamplePage(component: component, example: example) }
            }
        } else {
            MissingExample(id: name)
        }
    }
}

/// The second page after the list of examples, so it has the small title.
private struct ExamplePage: View {
    let component: CatalogComponent
    let example: CatalogExample

    var body: some View {
        ExampleSets.view(component.component, example.id)
            .navigationTitle(component.component)
            .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CatalogHome: View {
    @State private var fullScreen: String?
    private var isFullScreen: Binding<Bool> {
        Binding { fullScreen != nil } set: { if !$0 { fullScreen = nil } }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("用元件庫做的產品") {
                    ForEach(Products.all, id: \.name) { product in
                        Button(product.title) { fullScreen = product.name }
                    }
                }
                ForEach(Catalog.groups, id: \.name) { group in
                    Section(group.name) {
                        ForEach(group.components, id: \.component) { component in
                            NavigationLink {
                                List(component.examples.filter { $0.proof != true && $0.only == nil }) { example in
                                    if example.fullScreen == true {
                                        Button {
                                            fullScreen = component.component + "/" + example.id
                                        } label: {
                                            ItemRow(example.title, subtitle: example.detail)
                                        }
                                        .foregroundStyle(.primary)
                                    } else {
                                        NavigationLink {
                                            ExamplePage(component: component, example: example)
                                        } label: {
                                            ItemRow(example.title, subtitle: example.detail)
                                        }
                                    }
                                }
                                .navigationTitle(component.component)
                            } label: {
                                ItemRow(component.component, subtitle: component.summary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("元件庫")
        }
        .fullScreenCover(isPresented: isFullScreen) {
            // A whole app, with bars of its own at its lower edge: it ends above the button that closes it.
            VStack {
                CatalogScene(fullScreen ?? "")
                Button("關閉範例") { fullScreen = nil }.buttonStyle(.glass)
            }
        }
    }
}
