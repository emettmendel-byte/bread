import SwiftData
import SwiftUI

/// The Notes tab. Placeholder: built in docs/tasks/3-notes.md.
struct NotesView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("Notes aren't built yet", systemImage: "note.text")
                .navigationTitle("Notes")
        }
    }
}
