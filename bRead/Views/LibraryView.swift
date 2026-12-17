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

    @Query(
        filter: #Predicate<Book> { $0.statusRaw == "wantToRead" },
        sort: \Book.addedAt,
        order: .reverse
    )
    private var wantToRead: [Book]

    @State private var sheet: Sheet?
    @State private var bookToRead: Book?
    /// Opens once the pages sheet has closed, because two presentations can't overlap.
    @State private var bookToReadNext: Book?
    @State private var removal: Removal?
    @State private var removeFailed = false
    /// Counts changes the reader makes here, to trigger haptics.
    @State private var changes = 0

    enum Sheet: Identifiable {
        case search, scan
        case pages(Book)

        var id: String {
            switch self {
            case .search: "search"
            case .scan: "scan"
            case .pages(let book): book.openLibraryKey
            }
        }
    }

    /// A book waiting for the reader to confirm. The text is copied up front,
    /// so the alert never reads from a book that was just deleted.
    struct Removal {
        let book: Book
        let title: String
        let warning: String

        init(_ book: Book) {
            self.book = book
            title = book.title
            warning = LibraryShelf.removalWarning(for: book)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if reading.isEmpty && wantToRead.isEmpty && finished.isEmpty {
                    emptyState
                } else {
                    bookList
                }
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .largeTitle) {
                    Text("Library")
                        .font(.largeTitle.bold())
                        .fontDesign(.serif)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Scan barcode", systemImage: "barcode.viewfinder") { sheet = .scan }
                    Button("Search for a book", systemImage: "plus") { sheet = .search }
                }
            }
            .sheet(item: $sheet, onDismiss: openPendingSession) { sheet in
                Group {
                    switch sheet {
                    case .search: BookSearchView()
                    case .scan: ScanBookView()
                    case .pages(let book): BookPagesView(book: book) { bookToReadNext = book }
                    }
                }
                .modifier(LargeFirstSheet())
            }
            .fullScreenCover(item: $bookToRead) { ReadingSessionView(book: $0) }
            .alert(
                "Remove \(removal?.title ?? "this book")?",
                isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
                presenting: removal
            ) { removal in
                Button("Remove", role: .destructive) { remove(removal.book) }
                Button("Cancel", role: .cancel) {}
            } message: { removal in
                Text(removal.warning)
            }
            .alert("Couldn't remove the book", isPresented: $removeFailed) {
            } message: {
                Text("Nothing was deleted. Try again.")
            }
            .sensoryFeedback(.impact(weight: .light), trigger: changes)
        }
    }

    private var bookList: some View {
        let current = LibraryShelf.ordered(reading)
        return List {
            if let lead = current.first {
                Section("Currently Reading") {
                    LeadBookRow(
                        book: lead,
                        onRead: { read(lead) },
                        onEditPages: { sheet = .pages(lead) }
                    )
                    .modifier(currentBookActions(lead))
                    .id(lead.openLibraryKey)
                    ForEach(current.dropFirst()) { book in
                        row(book, value: book.progressLabel)
                            .modifier(currentBookActions(book))
                    }
                }
            }
            if !wantToRead.isEmpty {
                Section("Want to Read") {
                    ForEach(wantToRead) { book in
                        row(book)
                            .modifier(actions(book, moveTitle: "Now Reading", symbol: "book", to: .reading))
                    }
                }
            }
            if !finished.isEmpty {
                Section("Finished") {
                    ForEach(finished) { book in
                        row(book)
                            .modifier(actions(book, moveTitle: "Reading again", symbol: "arrow.uturn.backward", to: .reading))
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .headerProminence(.increased)
    }

    private func row(_ book: Book, value: String? = nil) -> some View {
        Button {
            sheet = .pages(book)
        } label: {
            BookRowContent(
                title: book.title,
                authorLine: book.authorLine,
                coverID: book.coverID,
                detail: book.activeSession == nil ? nil : "Session running",
                value: value
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Updates your page")
    }

    /// A book can't be finished while its session is still being timed.
    private func currentBookActions(_ book: Book) -> BookActions {
        actions(book, moveTitle: "Finished", symbol: "checkmark", to: .finished, canMove: book.activeSession == nil)
    }

    private func actions(
        _ book: Book, moveTitle: String, symbol: String, to status: ReadingStatus, canMove: Bool = true
    ) -> BookActions {
        BookActions(
            moveTitle: moveTitle,
            moveSymbol: symbol,
            canMove: canMove,
            onMove: {
                changes += 1
                withAnimation(.bread) { book.status = status }
            },
            onRemove: {
                changes += 1
                removal = Removal(book)
            }
        )
    }

    private func read(_ book: Book) {
        changes += 1
        if book.status != .reading { book.status = .reading }
        bookToRead = book
    }

    private func openPendingSession() {
        guard let book = bookToReadNext else { return }
        bookToReadNext = nil
        read(book)
    }

    private func remove(_ book: Book) {
        do {
            try withAnimation(.bread) { try LibraryShelf.remove(book, from: context) }
            changes += 1
        } catch {
            removeFailed = true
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

/// Swipe and long-press actions shared by every book in the Library.
private struct BookActions: ViewModifier {
    let moveTitle: String
    let moveSymbol: String
    let canMove: Bool
    let onMove: () -> Void
    let onRemove: () -> Void

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading) {
                if canMove {
                    Button(moveTitle, systemImage: moveSymbol, action: onMove)
                        .tint(.accentColor)
                }
            }
            .swipeActions(edge: .trailing) {
                // Not `role: .destructive`: that hides the row before the reader has confirmed.
                Button("Remove", systemImage: "trash", action: onRemove)
                    .tint(.red)
            }
            .contextMenu {
                if canMove {
                    Button(moveTitle, systemImage: moveSymbol, action: onMove)
                }
                Button("Remove", systemImage: "trash", role: .destructive, action: onRemove)
            }
    }
}

/// Opens a sheet at full height, and lets the reader pull it down to half.
private struct LargeFirstSheet: ViewModifier {
    @State private var detent = PresentationDetent.large

    func body(content: Content) -> some View {
        content
            .presentationDetents([.medium, .large], selection: $detent)
            .presentationDragIndicator(.visible)
    }
}

#Preview("Empty") {
    LibraryView()
        .modelContainer(for: Book.self, inMemory: true)
}

#if DEBUG
#Preview("With books") {
    LibraryView()
        .modelContainer(PreviewData.container())
}
#endif
