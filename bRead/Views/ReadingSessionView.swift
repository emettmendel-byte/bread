import SwiftData
import SwiftUI

/// Times a reading session. Present with `.fullScreenCover`.
/// Placeholder: built in docs/tasks/1-reading-session.md.
struct ReadingSessionView: View {
    let book: Book
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ContentUnavailableView("Reading sessions aren't built yet", systemImage: "timer")
                .navigationTitle(book.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "chevron.down") { dismiss() }
                    }
                }
        }
    }
}
