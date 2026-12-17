import Foundation
import SwiftData
import Testing
@testable import bRead

@MainActor
struct LibraryShelfTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func makeContext() throws -> ModelContext {
        ModelContext(try ModelContainer(
            for: Book.self, ReadingSession.self, SessionNote.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ))
    }

    private func addBook(_ key: String, addedHoursAgo: Double, to context: ModelContext) -> Book {
        let book = Book(openLibraryKey: key, title: key, authors: [], addedAt: now.addingTimeInterval(-addedHoursAgo * 3600))
        context.insert(book)
        return book
    }

    @discardableResult
    private func addSession(_ book: Book, hoursAgo: Double, ended: Bool = true, to context: ModelContext) -> ReadingSession {
        let start = now.addingTimeInterval(-hoursAgo * 3600)
        let session = ReadingSession(book: book, startedAt: start)
        context.insert(session)
        if ended { session.end(at: start.addingTimeInterval(25 * 60)) }
        return session
    }

    // MARK: Lead book

    @Test func leadsWithTheMostRecentlyReadBook() throws {
        let context = try makeContext()
        let older = addBook("older", addedHoursAgo: 90, to: context)
        let recent = addBook("recent", addedHoursAgo: 100, to: context)
        let unread = addBook("unread", addedHoursAgo: 1, to: context)
        addSession(older, hoursAgo: 50, to: context)
        addSession(recent, hoursAgo: 80, to: context)
        addSession(recent, hoursAgo: 5, to: context)
        #expect(LibraryShelf.ordered([unread, older, recent]).map(\.title) == ["recent", "older", "unread"])
    }

    @Test func aRunningSessionLeadsEvenIfAnotherBookWasReadLater() throws {
        let context = try makeContext()
        let running = addBook("running", addedHoursAgo: 90, to: context)
        let later = addBook("later", addedHoursAgo: 80, to: context)
        addSession(running, hoursAgo: 10, ended: false, to: context)
        addSession(later, hoursAgo: 2, to: context)
        #expect(LibraryShelf.ordered([later, running]).first?.title == "running")
    }

    @Test func theBookBeingTimedLeadsOverAPausedOne() throws {
        let context = try makeContext()
        let timed = addBook("timed", addedHoursAgo: 90, to: context)
        let paused = addBook("paused", addedHoursAgo: 80, to: context)
        addSession(timed, hoursAgo: 10, ended: false, to: context)
        addSession(paused, hoursAgo: 2, ended: false, to: context).pause(at: now)
        #expect(LibraryShelf.ordered([paused, timed]).map(\.title) == ["timed", "paused"])
    }

    @Test func leadsWithTheNewestBookWhenNothingWasRead() throws {
        let context = try makeContext()
        let old = addBook("old", addedHoursAgo: 9, to: context)
        let new = addBook("new", addedHoursAgo: 1, to: context)
        #expect(LibraryShelf.ordered([old, new]).first?.title == "new")
        #expect(LibraryShelf.ordered([]).isEmpty)
    }

    // MARK: Removing

    @Test func removingABookDeletesItsRecordingsOnly() throws {
        let context = try makeContext()
        let book = addBook("removed", addedHoursAgo: 9, to: context)
        let other = addBook("kept", addedHoursAgo: 9, to: context)
        let removedURL = try VoiceNoteStore.newRecordingURL()
        let keptURL = try VoiceNoteStore.newRecordingURL()
        defer { VoiceNoteStore.delete(keptURL.lastPathComponent) }
        for (owner, url) in [(book, removedURL), (other, keptURL)] {
            try Data("audio".utf8).write(to: url)
            let session = addSession(owner, hoursAgo: 3, to: context)
            context.insert(SessionNote(
                session: session, title: "", points: [], transcript: "", audioFileName: url.lastPathComponent
            ))
        }
        addSession(book, hoursAgo: 2, to: context)
        try context.save()

        try LibraryShelf.remove(book, from: context)

        #expect(!FileManager.default.fileExists(atPath: removedURL.path))
        #expect(FileManager.default.fileExists(atPath: keptURL.path))
        #expect(try context.fetch(FetchDescriptor<Book>()).map(\.title) == ["kept"])
        #expect(try context.fetchCount(FetchDescriptor<ReadingSession>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SessionNote>()) == 1)
    }

    @Test func theWarningNamesWhatWillBeDeleted() throws {
        let context = try makeContext()
        let book = addBook("book", addedHoursAgo: 9, to: context)
        #expect(!LibraryShelf.removalWarning(for: book).contains("deletes"))
        let session = addSession(book, hoursAgo: 3, to: context)
        addSession(book, hoursAgo: 2, to: context)
        context.insert(SessionNote(session: session, title: "", points: [], transcript: "", audioFileName: "a.m4a"))
        let warning = LibraryShelf.removalWarning(for: book)
        #expect(warning.contains("2 reading sessions"))
        #expect(warning.contains("1 note"))
        #expect(warning.contains("1 voice recording"))
    }

    // MARK: Last session and pages

    @Test func describesTheDayOfTheLastSession() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt // `now` is 13:46 GMT.
        func line(hoursAgo: Double) -> String {
            let start = now.addingTimeInterval(-hoursAgo * 3600)
            let session = ReadingSession(startedAt: start)
            session.end(at: start.addingTimeInterval(30))
            return LibraryShelf.lastReadLine(for: session, now: now, calendar: calendar)
        }
        #expect(line(hoursAgo: 2) == "Read today for under a minute")
        #expect(line(hoursAgo: 15).hasPrefix("Read yesterday"))
        #expect(line(hoursAgo: 72).hasPrefix("Read 3 days ago"))
        #expect(line(hoursAgo: 24 * 30).hasPrefix("Read on "))
    }

    @Test func progressIsLeftOutWhenUnknown() {
        let book = Book(openLibraryKey: "a", title: "", authors: [])
        #expect(book.pageLine == nil)
        book.currentPage = 12
        #expect(book.pageLine == "Page 12")
        #expect(book.progressLabel == nil)
        book.pageCount = 48
        #expect(book.pageLine == "Page 12 of 48")
        #expect(book.progressLabel != nil)
    }

    @Test(arguments: [
        ("", "", true), ("12", "", true), ("", "300", true), ("300", "300", true), ("0", "300", true),
        ("٣٢", "300", true), ("301", "300", false), ("1", "0", false), ("12a", "300", false),
    ])
    func validatesTypedPages(current: String, count: String, isValid: Bool) {
        var entry = PageEntry(currentPage: nil, pageCount: nil)
        entry.currentText = current
        entry.countText = count
        #expect((entry.problem == nil) == isValid)
    }
}
