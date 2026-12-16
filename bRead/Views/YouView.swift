import SwiftData
import SwiftUI

/// The You tab. Placeholder: built in docs/tasks/4-import.md.
struct YouView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("Import isn't built yet", systemImage: "square.and.arrow.down")
                .navigationTitle("You")
        }
    }
}
