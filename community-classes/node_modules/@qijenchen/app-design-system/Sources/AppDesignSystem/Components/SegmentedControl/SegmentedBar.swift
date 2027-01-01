import SwiftUI

extension View {
    /// Keeps the segments that switch the page below the title while the page scrolls. Write it behind the list, or
    /// behind the group of pages, with a `Picker` inside. Rules: SegmentedControl.spec.md.
    ///
    /// - Parameter isPresented: Whether the segments are there now, for example only while somebody searches.
    public func segmentedBar<Segments: View>(
        isPresented: Bool = true, @ViewBuilder segments: () -> Segments
    ) -> some View {
        let segments = segments()
        return barAboveList(isPresented: isPresented) { segments.modifier(SegmentsOfPage()) }
    }
}

private struct SegmentsOfPage: ViewModifier {
    func body(content: Content) -> some View {
        Group {
            if #available(iOS 27, *) {
                // Looks the same, and VoiceOver says that these are tabs.
                content.pickerStyle(.tabs)
            } else {
                content.pickerStyle(.segmented)
            }
        }
        .pageMarginsOfBar()
    }
}
