import Foundation
import Observation
import SwiftData

/// Adds the books in an export to the library. Only ever adds: books already there are left alone,
/// so the same file can be imported again safely.
@Observable
final class LibraryImporter: Identifiable {
    enum Phase: Equatable {
        case ready
        case importing
        case finished(Ending)
    }

    enum Ending: Equatable {
        case complete
        case cancelled
        /// Open Library stopped answering, so the rest were left for later.
        case connectionLost
        case saveFailed
    }

    let file: ImportFile
    private(set) var phase: Phase = .ready

    /// Books still to add, counted once each.
    private(set) var pending: [ImportedBook] = []
    /// Books skipped because they are already in the library.
    private(set) var alreadyInLibrary = 0
    /// Rows that repeat another book in the same file.
    private(set) var repeatedInFile = 0
    private(set) var added = 0
    /// Added books that Open Library doesn't have, so they have no cover.
    private(set) var unmatched: [ImportedBook] = []

    /// Books to add in this run, and how many are done.
    private(set) var total = 0
    private(set) var completed = 0

    private let context: ModelContext
    private let lookup: BookLookup
    private var index = LibraryIndex()
    private var history: ImportHistory
    private var task: Task<Void, Never>?

    private static let simultaneousLookups = 3
    private static let failuresBeforeStopping = 3

    init(
        file: ImportFile,
        context: ModelContext,
        lookup: BookLookup = .openLibrary,
        history: ImportHistory = ImportHistory()
    ) throws {
        self.file = file
        self.context = context
        self.lookup = lookup
        self.history = history

        index = LibraryIndex(try context.fetch(FetchDescriptor<Book>()))
        var fileIndex = LibraryIndex()
        // Current books first, so they are in place even if the import is stopped early.
        let order: [ReadingStatus] = [.reading, .finished, .wantToRead]
        for book in order.flatMap({ status in file.books.filter { $0.status == status } }) {
            if isInLibrary(book) {
                alreadyInLibrary += 1
            } else if fileIndex.contains(book) {
                repeatedInFile += 1
            } else {
                fileIndex.insert(book)
                pending.append(book)
            }
        }
    }

    private func isInLibrary(_ book: ImportedBook) -> Bool {
        index.contains(book) || history.bookKey(for: book.sourceKey).map(index.keys.contains) == true
    }

    func pendingCount(_ status: ReadingStatus) -> Int {
        pending.count { $0.status == status }
    }

    /// The shortest the import can take, at one request per book.
    var minimumDuration: Duration { lookup.interval * pending.count }

    /// Starts, or carries on with whatever is still pending.
    func start() {
        guard phase != .importing, !pending.isEmpty else { return }
        task = Task { await run() }
    }

    func cancel() {
        task?.cancel()
    }

    func run() async {
        guard phase != .importing else { return }
        phase = .importing
        total = pending.count
        completed = 0

        let ending = await importPending()
        phase = .finished(ending)
    }

    /// Adds the remaining books with only what the export says about them.
    func addPendingWithoutMatching() {
        guard phase != .importing else { return }
        do {
            for book in pending { try add(book, match: nil) }
            phase = .finished(.complete)
        } catch {
            phase = .finished(.saveFailed)
        }
    }

    private enum Outcome: Sendable {
        case found(BookSearchResult?)
        case failed
    }

    private func importPending() async -> Ending {
        let pacer = RequestPacer(interval: lookup.interval)
        let lookup = lookup
        var queue = pending.makeIterator()
        var failuresInARow = 0

        return await withTaskGroup(of: (ImportedBook, Outcome).self) { group in
            func lookUpNext() {
                guard let book = queue.next() else { return }
                group.addTask {
                    do {
                        return (book, .found(try await lookup.find(book, pacer: pacer)))
                    } catch {
                        return (book, .failed)
                    }
                }
            }
            for _ in 0..<Self.simultaneousLookups { lookUpNext() }

            while let (book, outcome) = await group.next() {
                if Task.isCancelled {
                    group.cancelAll()
                    return .cancelled
                }
                switch outcome {
                case .found(let match):
                    failuresInARow = 0
                    do {
                        try add(book, match: match)
                    } catch {
                        group.cancelAll()
                        return .saveFailed
                    }
                case .failed:
                    // Stays pending, so it can be tried again.
                    failuresInARow += 1
                    if failuresInARow == Self.failuresBeforeStopping {
                        group.cancelAll()
                        return .connectionLost
                    }
                }
                completed += 1
                lookUpNext()
            }
            return pending.isEmpty ? .complete : .connectionLost
        }
    }

    private func add(_ imported: ImportedBook, match: BookSearchResult?) throws {
        // The key is unique in SwiftData, and inserting a second book with it would overwrite the first.
        if let match, index.keys.contains(match.key) {
            alreadyInLibrary += 1
            history.record(imported.sourceKey, as: match.key)
        } else if isInLibrary(imported) {
            alreadyInLibrary += 1
        } else {
            let book = Book(imported, match: match)
            context.insert(book)
            do {
                try context.save()
            } catch {
                context.delete(book)
                throw error
            }
            index.insert(book)
            history.record(imported.sourceKey, as: book.openLibraryKey)
            added += 1
            if match == nil { unmatched.append(imported) }
        }
        pending.removeAll { $0 == imported }
    }
}

/// Every way a book in the library can be recognized.
private struct LibraryIndex {
    private(set) var keys: Set<String> = []
    private var isbns: Set<String> = []
    private var titleKeys: Set<String> = []

    init(_ books: [Book] = []) {
        books.forEach { insert($0) }
    }

    func contains(_ book: ImportedBook) -> Bool {
        keys.contains(book.sourceKey)
            || book.isbn.map(isbns.contains) == true
            || book.titleKey.map(titleKeys.contains) == true
    }

    mutating func insert(_ book: Book) {
        insert(
            key: book.openLibraryKey,
            isbn: book.isbn.flatMap(BookMatching.isbn13),
            titleKey: BookMatching.titleKey(title: book.title, authors: book.authors)
        )
    }

    mutating func insert(_ book: ImportedBook) {
        insert(key: book.sourceKey, isbn: book.isbn, titleKey: book.titleKey)
    }

    private mutating func insert(key: String, isbn: String?, titleKey: String?) {
        keys.insert(key)
        if let isbn { isbns.insert(isbn) }
        if let titleKey { titleKeys.insert(titleKey) }
    }
}

extension Book {
    /// A book from an export, with Open Library's details when it was found there.
    convenience init(_ imported: ImportedBook, match: BookSearchResult?) {
        if let match {
            self.init(result: match, isbn: imported.isbn)
            // The export knows which edition the reader has.
            if let pageCount = imported.pageCount { self.pageCount = pageCount }
        } else {
            self.init(
                openLibraryKey: imported.sourceKey,
                title: imported.title,
                authors: imported.authors,
                firstPublishYear: imported.publishYear,
                isbn: imported.isbn,
                pageCount: imported.pageCount
            )
        }
        if let addedAt = imported.addedAt { self.addedAt = addedAt }
        status = imported.status
        // Setting `status` stamps now, so the real date goes in afterwards. Unknown stays unknown.
        finishedAt = imported.finishedAt
    }
}
