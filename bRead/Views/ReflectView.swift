import SwiftData
import SwiftUI

/// Records a voice note about an ended session and saves it as a `SessionNote`.
/// Present with `.sheet`; it dismisses itself on Skip or Done.
/// Placeholder: built in docs/tasks/2-reflect.md.
struct ReflectView: View {
    let session: ReadingSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ContentUnavailableView("Reflect isn't built yet", systemImage: "mic")
                .navigationTitle("Reflect")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Skip") { dismiss() }
                    }
                }
        }
    }
}
