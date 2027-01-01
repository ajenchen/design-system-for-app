import SpecRecorder
import SwiftUI

@main
struct CommunityClassesApp: App {
    var body: some Scene {
        WindowGroup {
            // Shows the first screen again for each recording. In a release build it is just its content.
            RecordingStage { _ in WorkshopsView() }
        }
    }
}
