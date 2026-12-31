import SwiftUI

/// The × that takes a photo away again: white on a disc of one colour, as in Messages and TestFlight.
struct RemoveMark: View {
    let disc: Color

    var body: some View {
        // The colours are said here, because inside of a button everything else takes the accent colour.
        Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, disc)
    }
}
