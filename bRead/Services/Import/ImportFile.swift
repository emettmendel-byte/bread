import Foundation

/// One book from an export, before it is matched to Open Library.
nonisolated struct ImportedBook: Hashable, Sendable {
    /// Saved as the book's key when Open Library doesn't have it, e.g. "goodreads:42036538".
    var sourceKey: String
    var title: String
    var authors: [String]
    /// Always an ISBN-13.
    var isbn: String?
    var pageCount: Int?
    var publishYear: Int?
    var status: ReadingStatus
    var addedAt: Date?
    var finishedAt: Date?

    var titleKey: String? { BookMatching.titleKey(title: title, authors: authors) }
}

/// The books in a Goodreads or StoryGraph export.
nonisolated struct ImportFile: Sendable {
    enum Source: String, Sendable {
        case goodreads = "Goodreads"
        case storyGraph = "StoryGraph"
    }

    enum ReadError: LocalizedError, Equatable {
        case unreadable
        case cutShort
        case unknownFormat
        case noBooks

        var errorDescription: String? {
            switch self {
            case .unreadable: "Couldn't read this file"
            case .cutShort: "This file is incomplete"
            case .unknownFormat: "Not a Goodreads or StoryGraph export"
            case .noBooks: "No books in this file"
            }
        }

        var recoverySuggestion: String? {
            switch self {
            case .unreadable:
                "Make sure the file has finished downloading, then try again."
            case .cutShort:
                "The file ends in the middle of a book. Download the export again and choose the new file."
            case .unknownFormat:
                "The column names don't match either one. Choose the CSV file you exported, without changing its first row."
            case .noBooks:
                "The export has column names but no books."
            }
        }
    }

    var source: Source
    var books: [ImportedBook]
    /// Books on shelves bRead has no place for, such as "did-not-finish" or "paused".
    var otherShelfCount = 0

    /// Reads a file picked by the user, off the main actor because it may still be in iCloud.
    @concurrent
    static func read(from url: URL) async throws -> ImportFile {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }

        var coordinationError: NSError?
        var result: Result<Data, any Error> = .failure(ReadError.unreadable)
        // Coordinating makes iCloud and other providers download the file first.
        NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinationError) { url in
            result = Result { try Data(contentsOf: url) }
        }
        guard coordinationError == nil, let data = try? result.get() else { throw ReadError.unreadable }
        return try ImportFile(data: data)
    }

    init(data: Data) throws {
        let rows: [[String]]
        do {
            rows = try CSVParser.parse(data)
        } catch CSVParser.ParseError.unterminatedQuote {
            throw ReadError.cutShort
        } catch {
            throw ReadError.unreadable
        }

        guard let header = rows.first else { throw ReadError.unknownFormat }
        let columns = Dictionary(
            header.enumerated().map { ($1.trimmingCharacters(in: .whitespaces), $0) },
            uniquingKeysWith: { first, _ in first }
        )
        if columns.keys.contains(all: ["Book Id", "Title", "Author", "Exclusive Shelf"]) {
            source = .goodreads
        } else if columns.keys.contains(all: ["Title", "Authors", "Read Status"]) {
            source = .storyGraph
        } else {
            throw ReadError.unknownFormat
        }

        books = []
        for values in rows.dropFirst() {
            let row = Row(columns: columns, values: values)
            guard let title = row["Title"] else { continue }
            let shelf = row[source == .goodreads ? "Exclusive Shelf" : "Read Status"]
            guard let status = Self.status(forShelf: shelf) else {
                otherShelfCount += 1
                continue
            }
            books.append(source == .goodreads
                ? Self.goodreadsBook(row, title: title, status: status)
                : Self.storyGraphBook(row, title: title, status: status))
        }
        guard !books.isEmpty || otherShelfCount > 0 else { throw ReadError.noBooks }
    }

    static func status(forShelf shelf: String?) -> ReadingStatus? {
        switch shelf?.lowercased() {
        case "to-read": .wantToRead
        case "currently-reading": .reading
        case "read": .finished
        default: nil
        }
    }

    private static func goodreadsBook(_ row: Row, title: String, status: ReadingStatus) -> ImportedBook {
        let authors = [row["Author"]].compactMap(\.self) + names(row["Additional Authors"])
        let isbn = [row["ISBN13"], row["ISBN"]].compactMap(\.self).lazy.compactMap(BookMatching.isbn13).first
        return ImportedBook(
            sourceKey: "goodreads:" + (row["Book Id"] ?? fallbackID(title: title, authors: authors)),
            title: title,
            authors: authors.map { $0.split(separator: " ").joined(separator: " ") },
            isbn: isbn,
            pageCount: row["Number of Pages"].flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil },
            publishYear: (row["Original Publication Year"] ?? row["Year Published"]).flatMap { Int($0) },
            status: status,
            addedAt: date(row["Date Added"]),
            finishedAt: status == .finished ? date(row["Date Read"]) : nil
        )
    }

    private static func storyGraphBook(_ row: Row, title: String, status: ReadingStatus) -> ImportedBook {
        let authors = names(row["Authors"])
        // "Dates Read" holds every read, e.g. "2023/01/20-2023/02/01, 2024/05/02".
        let lastRead = row["Dates Read"]?.split(separator: ",").last?.split(separator: "-").last
        return ImportedBook(
            // The UID column holds an ISBN or StoryGraph's own ID.
            sourceKey: "storygraph:" + (row["ISBN/UID"] ?? fallbackID(title: title, authors: authors)),
            title: title,
            authors: authors,
            isbn: row["ISBN/UID"].flatMap(BookMatching.isbn13),
            status: status,
            addedAt: date(row["Date Added"]),
            finishedAt: status == .finished ? date(row["Last Date Read"]) ?? date(lastRead.map(String.init)) : nil
        )
    }

    private static func names(_ list: String?) -> [String] {
        (list ?? "").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func fallbackID(title: String, authors: [String]) -> String {
        BookMatching.titleKey(title: title, authors: authors) ?? title
    }

    /// Both sites write "2023/08/27". Noon keeps the day the same if the time zone shifts a little.
    static func date(_ text: String?) -> Date? {
        let parts = (text ?? "").trimmingCharacters(in: .whitespaces)
            .split(whereSeparator: { $0 == "/" || $0 == "-" })
        guard parts.count == 3, parts[0].count == 4,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        let calendar = Calendar(identifier: .gregorian)
        let components = DateComponents(calendar: calendar, year: year, month: month, day: day, hour: 12)
        return components.isValidDate ? components.date : nil
    }

    private struct Row {
        let columns: [String: Int]
        let values: [String]

        /// The trimmed value, or nil when the column is missing or empty.
        subscript(_ column: String) -> String? {
            guard let index = columns[column], values.indices.contains(index) else { return nil }
            let value = values[index].trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
    }
}

nonisolated private extension Sequence<String> {
    func contains(all names: Set<String>) -> Bool { names.isSubset(of: self) }
}
