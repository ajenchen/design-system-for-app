import AppDesignSystem
import QuickLook
import SwiftUI

enum GalleryExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "grid": SeasonPhotos()
        case "viewer": SeasonPhotos(opened: .camp)
        default: MissingExample(id: id)
        }
    }
}

private struct SeasonPhotos: View {
    /// Five pixels, as between the photos of the library in Photos: `photos-library`.
    private let gap: CGFloat = 5 / 3

    var opened: Painting?
    @State private var shown: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: gap)], spacing: gap) {
                    ForEach(Painting.allCases) { painting in
                        Button {
                            shown = painting.file()
                        } label: {
                            Photo(painting.description, url: painting.file(), aspectRatio: 1, isRounded: false)
                                .photoInButton()
                        }
                    }
                }
            }
            // On an iPhone Duo the photos go on below the buttons at the side, as in Photos.
            .ignoresSafeArea(.container, edges: .horizontal)
            .navigationTitle("春季班的照片")
        }
        .quickLookPreview($shown, in: Painting.allCases.map { $0.file() })
        .onAppear { shown = opened?.file() }
    }
}
