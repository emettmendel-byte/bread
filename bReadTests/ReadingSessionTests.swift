import Foundation
import SwiftData
import Testing
@testable import bRead

@MainActor
struct ReadingSessionTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func makeContext() throws -> ModelContext {
        ModelContext(try ModelContainer(
            for: Book.self, ReadingSession.self, SessionNote.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ))
    }

    @Test func durationExcludesPauses() {
        let session = ReadingSession(startedAt: start)
        session.pause(at: start.addingTimeInterval(60))
        #expect(session.isPaused)
        session.resume(at: start.addingTimeInterval(500))
        session.end(at: start.addingTimeInterval(530))
        #expect(session.duration(at: start.addingTimeInterval(9_999)) == 90)
        #expect(!session.isActive)
    }

    @Test func endingMovesTheBookToTheLoggedPage() throws {
        let context = try makeContext()
        let book = Book(openLibraryKey: "/works/1", title: "Dune", authors: [], pageCount: 400)
        context.insert(book)
        let session = ReadingSession(book: book, startedAt: start, startPage: 50)
        context.insert(session)
        session.end(at: start.addingTimeInterval(60), endPage: 100)
        #expect(book.currentPage == 100)
        #expect(book.progress == 0.25)
        #expect(book.sessions.count == 1)
    }

    @Test func deletingABookDeletesItsSessionsAndNotes() throws {
        let context = try makeContext()
        let book = Book(openLibraryKey: "/works/1", title: "Dune", authors: [])
        context.insert(book)
        let session = ReadingSession(book: book, startedAt: start)
        context.insert(session)
        context.insert(SessionNote(session: session, title: "A", points: [], transcript: "a"))
        try context.save()
        context.delete(book)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ReadingSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SessionNote>()) == 0)
    }
}
