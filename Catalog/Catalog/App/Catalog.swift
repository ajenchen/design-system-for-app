import SwiftUI

/// What the `*.examples.json` file next to the examples of a component says. The same file names the recordings and the
/// pages in Storybook, so a title or a description is written once.
struct CatalogComponent: Decodable {
    let component: String
    let group: String
    let summary: String
    let examples: [CatalogExample]
}

struct CatalogExample: Decodable, Identifiable {
    let id: String
    let title: String
    let detail: String
    /// It only measures or tries something: it is recorded, but it is no example, so the list leaves it out.
    let proof: Bool?
    /// `test`: only tests open it, so the list leaves it out as well.
    let only: String?
    /// The example brings its own bars. Without it, the example is shown under a small title bar.
    let fullScreen: Bool?
}

enum Catalog {
    static let components: [CatalogComponent] = {
        let files = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return files
            .filter { $0.lastPathComponent.hasSuffix(".examples.json") }
            .map { file in
                do {
                    return try JSONDecoder().decode(CatalogComponent.self, from: Data(contentsOf: file))
                } catch {
                    fatalError("\(file.lastPathComponent): \(error)")
                }
            }
            .sorted { $0.component < $1.component }
    }()

    static let groups = ["基礎", "導覽", "動作", "清單", "輸入", "選擇", "顯示", "回饋", "畫面"].map { name in
        (name: name, components: components.filter { $0.group == name })
    }

    static func find(_ name: String) -> (CatalogComponent, CatalogExample)? {
        let parts = name.split(separator: "/").map(String.init)
        guard parts.count == 2, let component = components.first(where: { $0.component == parts[0] }) else { return nil }
        return component.examples.first { $0.id == parts[1] }.map { (component, $0) }
    }
}

/// The examples of one component. `id` is the id in its `*.examples.json`.
@MainActor
protocol ExampleSet {
    associatedtype Example: View
    @ViewBuilder static func example(_ id: String) -> Example
}

extension ExampleSet {
    static func erased(_ id: String) -> AnyView { AnyView(example(id)) }
}

/// Shown when the JSON file or the Swift file does not have the example. The recorder stops at it.
struct MissingExample: View {
    let id: String

    var body: some View {
        ContentUnavailableView("沒有這個範例", systemImage: "questionmark", description: Text(id))
            .accessibilityIdentifier("missing-example")
    }
}
