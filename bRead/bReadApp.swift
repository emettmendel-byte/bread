import SwiftData
import SwiftUI

@main
struct bReadApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Book.self, ReadingSession.self, SessionNote.self])
    }
}
