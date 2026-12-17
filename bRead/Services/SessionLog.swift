import Foundation
import SwiftData

/// Starts, finds and discards reading sessions. Every change is saved at once, so it survives the app being killed.
enum SessionLog {
    /// The book's session in progress, or a new one starting at the book's current page.
    ///
    /// A session that was paused stays paused. Starting a new one pauses any other book's
    /// timer, because the same minutes can't be spent on two books.
    static func open(_ book: Book, in context: ModelContext, at date: Date = .now) throws -> ReadingSession {
        let active = try activeSessions(in: context)
        if let existing = active.first(where: { $0.book?.persistentModelID == book.persistentModelID }) {
            return existing
        }
        active.forEach { $0.pause(at: date) }
        let session = ReadingSession(book: book, startedAt: date, startPage: book.currentPage)
        context.insert(session)
        try context.save()
        return session
    }

    /// Resumes a paused session, pausing any other book's timer.
    static func resume(_ session: ReadingSession, in context: ModelContext, at date: Date = .now) throws {
        for other in try activeSessions(in: context) where other.id != session.id {
            other.pause(at: date)
        }
        session.resume(at: date)
        try context.save()
    }

    /// Deletes a session started by mistake. The book's current page doesn't change.
    static func discard(_ session: ReadingSession, in context: ModelContext) throws {
        context.delete(session)
        try context.save()
    }

    /// Sessions in progress, newest first.
    private static func activeSessions(in context: ModelContext) throws -> [ReadingSession] {
        try context.fetch(FetchDescriptor(
            predicate: #Predicate<ReadingSession> { $0.endedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        ))
    }
}
