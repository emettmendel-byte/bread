import Foundation

/// Finds imported books on Open Library, slowly enough to stay within its limits.
nonisolated struct BookLookup: Sendable {
    var byISBN: @Sendable (String) async throws -> BookSearchResult?
    var search: @Sendable (String) async throws -> [BookSearchResult]
    /// Time between requests. Open Library allows one a second from apps that don't send contact details.
    var interval: Duration
    /// How long everything waits after each failed try. Its count is the number of retries.
    var backoff: [Duration]

    static let openLibrary = BookLookup(
        byISBN: { try await OpenLibrary.lookup(isbn: $0) },
        search: { try await OpenLibrary.search($0) },
        interval: .seconds(1),
        backoff: [.seconds(2), .seconds(5), .seconds(15)]
    )

    /// The matching book, or nil when Open Library doesn't have it. Throws when it can't be reached.
    func find(_ book: ImportedBook, pacer: RequestPacer) async throws -> BookSearchResult? {
        if let isbn = book.isbn,
           let result = try await request(pacer, { try await byISBN(isbn) }) {
            return result
        }
        guard let author = book.authors.first, book.titleKey != nil else { return nil }
        // Plain words only: Open Library reads characters like ":" as search operators.
        let query = BookMatching.normalizedTitle(book.title) + " " + BookMatching.normalize(author)
        return BookMatching.bestMatch(for: book, in: try await request(pacer) { try await search(query) })
    }

    private func request<T: Sendable>(
        _ pacer: RequestPacer,
        _ send: @Sendable () async throws -> T
    ) async throws -> T {
        for delay in backoff {
            try await pacer.waitForTurn()
            do {
                return try await send()
            } catch {
                try Task.checkCancellation()
                await pacer.pause(for: delay)
            }
        }
        try await pacer.waitForTurn()
        return try await send()
    }
}

/// Spaces out requests made by several tasks at once.
actor RequestPacer {
    private let interval: Duration
    private var nextTurn = ContinuousClock.now

    init(interval: Duration) {
        self.interval = interval
    }

    func waitForTurn() async throws {
        try Task.checkCancellation()
        // Loops because `pause` may push the next turn back while this one sleeps.
        while true {
            let now = ContinuousClock.now
            if nextTurn <= now {
                nextTurn = now + interval
                return
            }
            try await Task.sleep(until: nextTurn, clock: .continuous)
        }
    }

    /// Holds every waiting request back, not only the one that failed.
    func pause(for duration: Duration) {
        nextTurn = max(nextTurn, .now + duration)
    }
}
