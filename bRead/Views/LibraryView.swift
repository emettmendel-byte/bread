import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var context

    @Query(
        filter: #Predicate<Book> { $0.statusRaw == "reading" },
        sort: \Book.addedAt,
        order: .reverse
    )
    private var reading: [Book]

    @Query(
        filter: #Predicate<Book> { $0.statusRaw == "finished" },
        sort: \Book.finishedAt,
        order: .reverse
    )
    private var finished: [Book]

    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            Group {
                if reading.isEmpty && finished.isEmpty {
                    emptyState
                } else {
                    bookList
                }
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add book", systemImage: "plus") { isSearching = true }
                }
            }
            .sheet(isPresented: $isSearching) {
                BookSearchView()
            }
        }
    }

    private var bookList: some View {
        List {
            if !reading.isEmpty {
                Section("Currently Reading") {
                    ForEach(reading) { book in
                        row(book)
                            .swipeActions(edge: .leading) {
                                Button("Finished", systemImage: "checkmark") {
                                    withAnimation { book.status = .finished }
                                }
                                .tint(.green)
                            }
                    }
                }
            }
            if !finished.isEmpty {
                Section("Finished") {
                    ForEach(finished) { book in
                        row(book)
                            .swipeActions(edge: .leading) {
                                Button("Reading again", systemImage: "arrow.uturn.backward") {
                                    withAnimation { book.status = .reading }
                                }
                                .tint(.blue)
                            }
                    }
                }
            }
        }
    }

    private func row(_ book: Book) -> some View {
        BookRowContent(
            title: book.title,
            authorLine: book.authorLine,
            coverID: book.coverID,
            detail: book.firstPublishYear.map { String($0) }
        )
        .swipeActions(edge: .trailing) {
            Button("Remove", systemImage: "trash", role: .destructive) {
                withAnimation { context.delete(book) }
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No books yet", systemImage: "books.vertical")
        } description: {
            Text("Search for the book you're reading to add it to your library.")
        } actions: {
            Button("Find a book") { isSearching = true }
                .buttonStyle(.borderedProminent)
        }
    }
}

#Preview("Empty") {
    LibraryView()
        .modelContainer(for: Book.self, inMemory: true)
}

#Preview("With books") {
    let container = try! ModelContainer(
        for: Book.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    container.mainContext.insert(Book(
        openLibraryKey: "/works/OL893415W",
        title: "Dune",
        authors: ["Frank Herbert"],
        firstPublishYear: 1965,
        coverID: 11481354
    ))
    container.mainContext.insert(Book(
        openLibraryKey: "/works/OL27448W",
        title: "The Lord of the Rings",
        authors: ["J.R.R. Tolkien"],
        firstPublishYear: 1954,
        status: .finished
    ))
    return LibraryView()
        .modelContainer(container)
}
