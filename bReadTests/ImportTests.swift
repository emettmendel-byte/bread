import Foundation
import SwiftData
import Testing
@testable import bRead

struct CSVParserTests {
    @Test func quotedCommasQuotesAndLineBreaks() throws {
        let rows = try CSVParser.parse("a,b,c\n\"x, y\",\"say \"\"hi\"\"\",\"one\r\ntwo\"\n")
        #expect(rows == [["a", "b", "c"], ["x, y", "say \"hi\"", "one\r\ntwo"]])
    }

    @Test(arguments: ["a,b\r\n1,2\r\n", "a,b\n1,2", "a,b\r1,2\r", "\u{FEFF}a,b\r\n\r\n1,2\r\n"])
    func lineEndingsAndByteOrderMark(text: String) throws {
        #expect(try CSVParser.parse(Data(text.utf8)) == [["a", "b"], ["1", "2"]])
    }

    @Test func emptyFields() throws {
        #expect(try CSVParser.parse(",\"\",\n") == [["", "", ""]])
        #expect(try CSVParser.parse("") == [])
    }

    @Test func goodreadsISBNFormulas() throws {
        #expect(try CSVParser.parse("=\"9780000000002\",\"=\"\"9780000000002\"\"\"")
            == [["=\"9780000000002\"", "=\"9780000000002\""]])
    }

    @Test func accentsAndUTF16() throws {
        #expect(try CSVParser.parse(Data("Zoë,日本".utf8)) == [["Zoë", "日本"]])
        #expect(try CSVParser.parse("Zoë,b".data(using: .utf16)!) == [["Zoë", "b"]])
    }

    @Test func fileCutShortInsideQuotes() {
        #expect(throws: CSVParser.ParseError.unterminatedQuote) { try CSVParser.parse("a\n\"unfinished") }
    }
}

struct BookMatchingTests {
    @Test(arguments: [
        ("=\"0441013597\"", "9780441013593"),
        ("978-0-441-01359-3", "9780441013593"),
        ("080442957X", "9780804429573"),
    ])
    func normalizesISBNs(raw: String, expected: String) {
        #expect(BookMatching.isbn13(raw) == expected)
    }

    @Test(arguments: ["", "=\"\"", "0441013598", "9780441013594", "a1b2c3d4-0000"])
    func rejectsInvalidISBNs(raw: String) {
        #expect(BookMatching.isbn13(raw) == nil)
    }

    @Test func titleKeysIgnoreSeriesAccentsAndInitials() {
        #expect(BookMatching.titleKey(title: "The Café (Corner Street, #1)", authors: ["A. B. Écrivain"])
            == BookMatching.titleKey(title: "the cafe", authors: ["Anna Ecrivain"]))
        #expect(BookMatching.titleKey(title: "Saga, Vol. 1", authors: ["A B"])
            != BookMatching.titleKey(title: "Saga, Vol. 2", authors: ["A B"]))
        #expect(BookMatching.titleKey(title: "Alone", authors: []) == nil)
    }

    @Test func matchNeedsTitleAndAuthor() {
        let book = ImportedBook(sourceKey: "x:1", title: "Tides: A History", authors: ["Ann Author"], status: .finished)
        let summary = BookSearchResult(key: "/works/1", title: "Tides: A History", authorNames: ["Quick Summaries"])
        let other = BookSearchResult(key: "/works/2", title: "Rivers", authorNames: ["Ann Author"])
        let short = BookSearchResult(key: "/works/3", title: "Tides", authorNames: ["Ann Author"])
        let exact = BookSearchResult(key: "/works/4", title: "Tides: a history", authorNames: ["A. Author"])

        #expect(BookMatching.bestMatch(for: book, in: [summary, other]) == nil)
        #expect(BookMatching.bestMatch(for: book, in: [summary, short]) == short)
        #expect(BookMatching.bestMatch(for: book, in: [short, exact]) == exact)
    }
}

struct ImportFileTests {
    @Test func readsGoodreads() throws {
        let file = try ImportFile(data: Fixture.goodreads)
        #expect(file.source == .goodreads)
        #expect(file.books.map(\.status) == [.finished, .reading, .wantToRead])
        #expect(file.otherShelfCount == 1)

        let first = file.books[0]
        #expect(first.sourceKey == "goodreads:101")
        #expect(first.title == "Paper Boats, and Other Stories (Harbour, #1)")
        #expect(first.authors == ["Ann Author", "Bo Writer"])
        #expect(first.isbn == "9780441013593")
        #expect(first.pageCount == 320)
        #expect(first.publishYear == 1998)
        #expect(first.finishedAt == day(2023, 8, 27))
        #expect(first.addedAt == day(2023, 8, 1))
        #expect(file.books[1].isbn == nil)
        #expect(file.books[1].finishedAt == nil)
    }

    @Test func readsStoryGraph() throws {
        let file = try ImportFile(data: Fixture.storyGraph)
        #expect(file.source == .storyGraph)
        #expect(file.books.map(\.status) == [.finished, .finished, .reading, .wantToRead])
        #expect(file.otherShelfCount == 2)

        #expect(file.books[0].authors == ["Ann Author", "Bo Writer"])
        #expect(file.books[0].isbn == "9780441013593")
        #expect(file.books[0].finishedAt == day(2024, 5, 2))
        // No "Last Date Read", so the end of the latest range is used.
        #expect(file.books[1].finishedAt == day(2023, 2, 1))
        // StoryGraph's own ID, not an ISBN.
        #expect(file.books[2].isbn == nil)
        #expect(file.books[2].sourceKey == "storygraph:0f3c-example")
    }

    @Test func explainsUnusableFiles() {
        #expect(throws: ImportFile.ReadError.unknownFormat) { try ImportFile(data: Data("Title,Author\nA,B".utf8)) }
        #expect(throws: ImportFile.ReadError.unknownFormat) { try ImportFile(data: Data()) }
        #expect(throws: ImportFile.ReadError.noBooks) { try ImportFile(data: Data("Title,Authors,Read Status\n".utf8)) }
        #expect(throws: ImportFile.ReadError.cutShort) {
            try ImportFile(data: Data("Title,Authors,Read Status\n\"A,B".utf8))
        }
    }

    @Test func rejectsImpossibleDates() {
        #expect(ImportFile.date("2023/02/30") == nil)
        #expect(ImportFile.date("08/27/2023") == nil)
        #expect(ImportFile.date(nil) == nil)
    }
}

@MainActor
struct LibraryImporterTests {
    private let container = try! ModelContainer(
        for: Book.self, ReadingSession.self, SessionNote.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    private var context: ModelContext { container.mainContext }
    private let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: "ImportTests-\(UUID().uuidString)")!
    }

    private func books() throws -> [Book] {
        try context.fetch(FetchDescriptor<Book>(sortBy: [SortDescriptor(\.title)]))
    }

    /// Knows "Paper Boats" by ISBN and "Slow Trains" by title.
    private let lookup = BookLookup(
        byISBN: { isbn in
            isbn == "9780441013593"
                ? BookSearchResult(key: "/works/OL1W", title: "Paper Boats", authorNames: ["Ann Author"], coverID: 7, pageCount: 300)
                : nil
        },
        search: { query in
            query.hasPrefix("slow trains")
                ? [BookSearchResult(key: "/works/OL2W", title: "Slow Trains", authorNames: ["Cy Novelist"])]
                : []
        },
        interval: .zero,
        backoff: [.zero]
    )

    private func importer(_ data: Data, lookup: BookLookup? = nil) throws -> LibraryImporter {
        try LibraryImporter(file: ImportFile(data: data), context: context, lookup: lookup ?? self.lookup, history: ImportHistory(defaults: defaults))
    }

    @Test func importsWithShelvesDatesAndFallbackKeys() async throws {
        let importer = try importer(Fixture.goodreads)
        #expect(importer.pending.count == 3)
        await importer.run()

        #expect(importer.phase == .finished(.complete))
        #expect(importer.added == 3)
        #expect(importer.unmatched.map(\.sourceKey) == ["goodreads:103"])

        let byKey = Dictionary(uniqueKeysWithValues: try books().map { ($0.openLibraryKey, $0) })
        let finished = try #require(byKey["/works/OL1W"])
        #expect(finished.status == .finished)
        #expect(finished.finishedAt == day(2023, 8, 27))
        #expect(finished.addedAt == day(2023, 8, 1))
        #expect(finished.coverID == 7)
        #expect(finished.pageCount == 320)
        #expect(byKey["/works/OL2W"]?.status == .reading)
        #expect(byKey["goodreads:103"]?.status == .wantToRead)
    }

    @Test func secondImportAddsNothing() async throws {
        await (try importer(Fixture.goodreads)).run()
        let again = try importer(Fixture.goodreads)
        #expect(again.pending.isEmpty)
        #expect(again.alreadyInLibrary == 3)
        await again.run()
        #expect(try books().count == 3)
    }

    @Test func rowSavedUnderAShorterTitleIsRecognizedNextTime() async throws {
        let csv = Data("Book Id,Title,Author,Exclusive Shelf\n9,Slow Trains: A Memoir,Cy Novelist,read".utf8)
        await (try importer(csv)).run()
        #expect(try books().map(\.openLibraryKey) == ["/works/OL2W"])
        #expect(try importer(csv).alreadyInLibrary == 1)

        // Once removed from the library, it can be imported again.
        context.delete(try #require(try books().first))
        try context.save()
        #expect(try importer(csv).pending.count == 1)
    }

    @Test func sameBooksFromTheOtherSiteAreSkipped() async throws {
        await (try importer(Fixture.goodreads)).run()
        // Paper Boats by ISBN, Slow Trains by title and author.
        #expect(try importer(Fixture.storyGraph).alreadyInLibrary == 2)
    }

    @Test func neverChangesBooksAlreadyInTheLibrary() async throws {
        // Same work, but a different ISBN and title, so only the Open Library key gives it away.
        let mine = Book(openLibraryKey: "/works/OL1W", title: "Paper Boats (Illustrated)", authors: ["Ann Author"], status: .reading)
        mine.currentPage = 42
        context.insert(mine)

        let importer = try importer(Fixture.goodreads)
        #expect(importer.pending.count == 3)
        await importer.run()

        #expect(importer.added == 2)
        #expect(importer.alreadyInLibrary == 1)
        let kept = try #require(try books().first { $0.openLibraryKey == "/works/OL1W" })
        #expect(kept.title == "Paper Boats (Illustrated)")
        #expect(kept.status == .reading)
        #expect(kept.currentPage == 42)
    }

    @Test func repeatsInOneFileAreAddedOnce() async throws {
        let csv = """
        Book Id,Title,Author,Exclusive Shelf
        1,Night Garden,Di Poet,to-read
        2,"Night Garden (Green, #2)",Di Poet,read
        """
        let importer = try importer(Data(csv.utf8))
        #expect(importer.repeatedInFile == 1)
        await importer.run()
        #expect(try books().map(\.status) == [.finished])
        // No date in the export, so none is made up.
        #expect(try books().first?.finishedAt == nil)
    }

    @Test func failedLookupsStayPendingUntilTriedAgain() async throws {
        let offline = BookLookup(
            byISBN: { _ in throw URLError(.notConnectedToInternet) },
            search: { _ in throw URLError(.notConnectedToInternet) },
            interval: .zero,
            backoff: [.zero]
        )
        let importer = try importer(Fixture.goodreads, lookup: offline)
        await importer.run()
        #expect(importer.phase == .finished(.connectionLost))
        #expect(importer.pending.count == 3)
        #expect(try books().isEmpty)

        importer.addPendingWithoutMatching()
        #expect(importer.phase == .finished(.complete))
        #expect(try books().count == 3)
        #expect(try self.importer(Fixture.goodreads).pending.isEmpty)
    }

    @Test func retriesAfterAnError() async throws {
        let attempts = Attempts()
        let flaky = BookLookup(
            byISBN: { _ in
                if await attempts.next() == 1 { throw URLError(.badServerResponse) }
                return BookSearchResult(key: "/works/OL1W", title: "Paper Boats")
            },
            search: { _ in [] },
            interval: .zero,
            backoff: [.zero]
        )
        let csv = "Book Id,Title,Author,ISBN13,Exclusive Shelf\n1,Paper Boats,Ann Author,9780441013593,read"
        let importer = try importer(Data(csv.utf8), lookup: flaky)
        await importer.run()
        #expect(importer.phase == .finished(.complete))
        #expect(try books().map(\.openLibraryKey) == ["/works/OL1W"])
    }

    @Test func cancellingKeepsTheRestPending() async throws {
        let slow = BookLookup(
            byISBN: { _ in try await Task.sleep(for: .seconds(60)); return nil },
            search: { _ in try await Task.sleep(for: .seconds(60)); return [] },
            interval: .zero,
            backoff: []
        )
        let importer = try importer(Fixture.goodreads, lookup: slow)
        let run = Task { await importer.run() }
        while importer.phase != .importing { await Task.yield() }
        run.cancel()
        await run.value
        #expect(importer.phase == .finished(.cancelled))
        #expect(importer.pending.count == 3)
        #expect(try books().isEmpty)
    }

    @Test func requestsAreSpacedOut() async throws {
        let pacer = RequestPacer(interval: .milliseconds(40))
        let start = ContinuousClock.now
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<4 { group.addTask { try await pacer.waitForTurn() } }
            try await group.waitForAll()
        }
        #expect(ContinuousClock.now - start >= .milliseconds(120))
    }
}

private actor Attempts {
    private var count = 0
    func next() -> Int {
        count += 1
        return count
    }
}

private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
    Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
}

/// Made-up books in the real column layouts, checked 2026-12-15.
private enum Fixture {
    static let goodreads = Data(#"""
    Book Id,Title,Author,Author l-f,Additional Authors,ISBN,ISBN13,My Rating,Average Rating,Publisher,Binding,Number of Pages,Year Published,Original Publication Year,Date Read,Date Added,Bookshelves,Bookshelves with positions,Exclusive Shelf,My Review,Spoiler,Private Notes,Read Count,Owned Copies
    101,"Paper Boats, and Other Stories (Harbour, #1)",Ann  Author,"Author, Ann",Bo Writer,"=""0441013597""","=""9780441013593""",4,3.90,Example Press,Paperback,320,2005,1998,2023/08/27,2023/08/01,,,read,"Loved it.
    Two ""great"" lines, at least.",,,1,0
    102,Slow Trains,Cy Novelist,"Novelist, Cy",,"=""""","=""""",0,4.00,,Kindle Edition,,2011,,,2024/01/05,currently-reading,currently-reading (#1),currently-reading,,,,1,0
    103,Night Garden,Di Poet,"Poet, Di",,"=""""","=""""",0,4.00,,Hardcover,96,2020,2020,,2024/02/09,to-read,to-read (#1),to-read,,,,0,0
    104,Unfinished Business,Ed Scribe,"Scribe, Ed",,"=""""","=""""",0,4.00,,Hardcover,200,2020,2020,,2024/02/10,abandoned,abandoned (#1),abandoned,,,,0,0
    """#.replacing("\n", with: "\r\n").utf8)

    static let storyGraph = Data(#"""
    Title,Authors,Contributors,ISBN/UID,Format,Read Status,Date Added,Last Date Read,Dates Read,Read Count,Moods,Pace,Character- or Plot-Driven?,Strong Character Development?,Loveable Characters?,Diverse Characters?,Flawed Characters?,Star Rating,Review,Content Warnings,Content Warning Description,Tags,Owned?
    "Paper Boats, and Other Stories","Ann Author, Bo Writer","",9780441013593,paperback,read,2023/08/01,2024/05/02,"2023/08/01-2023/08/27, 2024/04/20-2024/05/02",2,"",,,,,,,4.25,"","","","",No
    Glass Hills,Flo Teller,"",,digital,read,2023/01/01,"",2023/01/20-2023/02/01,1,"",,,,,,,,"","","","",No
    Slow Trains,Cy Novelist,"",0f3c-example,digital,currently-reading,2024/01/05,"","",0,"",,,,,,,,"","","","",No
    Winter Maps,Gus Penman,"",,hardcover,to-read,2024/03/01,"","",0,"",,,,,,,,"","","","",Yes
    Half a Day,Hal Quill,"",,hardcover,did-not-finish,2024/03/01,"","",0,"",,,,,,,,"","","","",No
    Long Pause,Ida Reed,"",,hardcover,paused,2024/03/01,"","",0,"",,,,,,,,"","","","",No
    """#.utf8)
}
