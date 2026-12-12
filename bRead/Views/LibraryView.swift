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

    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable {
        case search, scan
        var id: String { rawValue }
    }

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
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Scan barcode", systemImage: "barcode.viewfinder") { sheet = .scan }
                    Button("Search for a book", systemImage: "plus") { sheet = .search }
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .search: BookSearchView()
                case .scan: ScanBookView()
                }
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
            Text("Scan the barcode on the book you're reading, or search for it.")
        } actions: {
            Button("Scan a barcode", systemImage: "barcode.viewfinder") { sheet = .scan }
                .buttonStyle(.borderedProminent)
            Button("Search by title") { sheet = .search }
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
