import SwiftUI

/// An app without anything. iOS gives a text the keyboard and its steps only inside an app.
@main
struct Host: App {
    var body: some Scene {
        WindowGroup { Color.clear }
    }
}
