import SwiftData
import SwiftUI

struct BookSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var library: [Book]

    @State private var query = ""
    @State private var phase: Phase = .idle

    enum Phase {
        case idle
        case loading
        case results([BookSearchResult])
        case failed
    }

    private var keysInLibrary: Set<String> {
        Set(library.map(\.openLibraryKey))
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Add a book")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(
                    text: $query,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Title, author or ISBN"
                )
                .task(id: query) { await search() }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .idle:
            ContentUnavailableView(
                "Find a book",
                systemImage: "magnifyingglass",
                description: Text("Search Open Library by title, author or ISBN.")
            )
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            ContentUnavailableView {
                Label("Couldn't search", systemImage: "wifi.exclamationmark")
            } description: {
                Text("Check your connection and try again.")
            } actions: {
                Button("Try again") { Task { await search(debounce: false) } }
            }
        case .results(let results) where results.isEmpty:
            ContentUnavailableView.search(text: query)
        case .results(let results):
            List(results) { result in
                resultRow(result)
            }
        }
    }

    private func resultRow(_ result: BookSearchResult) -> some View {
        let isAdded = keysInLibrary.contains(result.key)
        return HStack {
            BookRowContent(
                title: result.title,
                authorLine: result.authorLine,
                coverID: result.coverID,
                detail: result.firstPublishYear.map { String($0) }
            )
            Spacer()
            if isAdded {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .accessibilityLabel("In your library")
            } else {
                Button("Add to Currently Reading", systemImage: "plus.circle.fill") {
                    add(result)
                }
                .labelStyle(.iconOnly)
                .font(.title2)
                .buttonStyle(.borderless)
            }
        }
    }

    private func add(_ result: BookSearchResult) {
        guard !keysInLibrary.contains(result.key) else { return }
        withAnimation {
            context.insert(Book(result: result))
        }
    }

    private func search(debounce: Bool = true) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            phase = .idle
            return
        }
        if debounce {
            // `.task(id:)` cancels this when the query changes, so only the last keystroke searches.
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
        }
        phase = .loading
        do {
            let results = try await OpenLibrary.search(trimmed)
            guard !Task.isCancelled else { return }
            phase = .results(results)
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed
        }
    }
}

#Preview {
    BookSearchView()
        .modelContainer(for: Book.self, inMemory: true)
}
