import SwiftData
import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Library", systemImage: "books.vertical") { LibraryView() }
            Tab("Notes", systemImage: "note.text") { NotesView() }
            Tab("You", systemImage: "person.crop.circle") { YouView() }
        }
    }
}

extension Animation {
    /// The app's one spring. Use it for every state change.
    static let bread = Animation.spring(response: 0.35, dampingFraction: 0.8)
}

#if DEBUG
#Preview {
    RootView()
        .modelContainer(PreviewData.container())
}
#endif
