import Foundation
import SwiftData

/// One sitting with a book. Saved when the timer starts, so it survives the app being closed.
@Model
final class ReadingSession {
    @Attribute(.unique) var id: UUID
    var book: Book?
    var startedAt: Date
    /// Nil while the session is still in progress.
    var endedAt: Date?
    /// Reading time from stretches that already ended, so pauses are not counted.
    var accumulatedSeconds: Double
    /// Start of the stretch being timed now. Nil while paused or ended.
    var resumedAt: Date?
    var startPage: Int?
    var endPage: Int?
    @Relationship(deleteRule: .cascade, inverse: \SessionNote.session)
    var note: SessionNote?

    init(book: Book? = nil, startedAt: Date = .now, startPage: Int? = nil) {
        self.id = UUID()
        self.book = book
        self.startedAt = startedAt
        self.accumulatedSeconds = 0
        self.resumedAt = startedAt
        self.startPage = startPage
    }

    var isActive: Bool { endedAt == nil }
    var isPaused: Bool { isActive && resumedAt == nil }

    /// Reading time at `date`, excluding pauses.
    func duration(at date: Date = .now) -> TimeInterval {
        accumulatedSeconds + (resumedAt.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    func pause(at date: Date = .now) {
        guard isActive, resumedAt != nil else { return }
        accumulatedSeconds = duration(at: date)
        resumedAt = nil
    }

    func resume(at date: Date = .now) {
        guard isPaused else { return }
        resumedAt = date
    }

    /// Ends the session and moves the book to `endPage` if one was logged.
    func end(at date: Date = .now, endPage: Int? = nil) {
        guard isActive else { return }
        pause(at: date)
        endedAt = date
        self.endPage = endPage
        if let endPage { book?.currentPage = endPage }
    }
}
