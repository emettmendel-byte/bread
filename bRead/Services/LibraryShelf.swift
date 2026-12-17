import Foundation
import SwiftData

/// Which book the Library leads with, what it says about the last session, and removing a book for good.
enum LibraryShelf {
    /// Current books with the most recently read first. The book being timed always comes first, then paused ones,
    /// and books that were never read follow in the order they were added, newest first.
    static func ordered(_ books: [Book]) -> [Book] {
        let ranked = books.map { book in
            (book: book, activity: activity(of: book), lastRead: book.sessions.map(\.startedAt).max())
        }
        return ranked.sorted { a, b in
            if a.activity != b.activity { return a.activity > b.activity }
            switch (a.lastRead, b.lastRead) {
            case let (a?, b?) where a != b: return a > b
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.book.addedAt > b.book.addedAt
            }
        }
        .map(\.book)
    }

    /// 2 while being timed, 1 while paused, 0 with no session open.
    private static func activity(of book: Book) -> Int {
        guard let session = book.activeSession else { return 0 }
        return session.isPaused ? 1 : 2
    }

    /// Deletes the book with its sessions and notes, then their recordings.
    /// The recordings go last, so a failed save never leaves notes without their audio.
    static func remove(
        _ book: Book,
        from context: ModelContext,
        deleteRecording: (String) -> Void = VoiceNoteStore.delete
    ) throws {
        let recordings = book.sessions.compactMap { $0.note?.audioFileName }
        context.delete(book)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        recordings.forEach(deleteRecording)
    }

    /// Says exactly what goes with the book, so nothing is lost by surprise.
    static func removalWarning(for book: Book) -> String {
        let notes = book.sessions.compactMap(\.note)
        let recordings = notes.compactMap(\.audioFileName)
        var parts: [String] = []
        if !book.sessions.isEmpty {
            parts.append(book.sessions.count == 1 ? "1 reading session" : "\(book.sessions.count) reading sessions")
        }
        if !notes.isEmpty {
            parts.append(notes.count == 1 ? "1 note" : "\(notes.count) notes")
        }
        if !recordings.isEmpty {
            parts.append(recordings.count == 1 ? "1 voice recording" : "\(recordings.count) voice recordings")
        }
        guard !parts.isEmpty else { return "It has no reading sessions or notes." }
        return "This also deletes \(parts.formatted(.list(type: .and))). You can't undo this."
    }

    /// For example "Read yesterday for 25 min".
    static func lastReadLine(for session: ReadingSession, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: session.startedAt),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        let day = switch days {
        case ...0: "today"
        case 1: "yesterday"
        case 2...6: "\(days) days ago"
        default: "on \(session.startedAt.formatted(date: .abbreviated, time: .omitted))"
        }
        return "Read \(day) for \(readingTime(session.duration(at: now)))"
    }

    static func readingTime(_ seconds: TimeInterval) -> String {
        guard seconds >= 60 else { return "under a minute" }
        let minutes = Int(seconds) / 60
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

extension Book {
    /// The session being timed or paused now, if any.
    var activeSession: ReadingSession? {
        sessions.filter(\.isActive).max { $0.startedAt < $1.startedAt }
    }

    var lastFinishedSession: ReadingSession? {
        sessions.filter { !$0.isActive }.max { $0.startedAt < $1.startedAt }
    }

    /// "Page 212 of 658", or "Page 212" when the page count is unknown.
    var pageLine: String? {
        guard let currentPage else { return nil }
        return pageCount.map { "Page \(currentPage) of \($0)" } ?? "Page \(currentPage)"
    }

    /// For example "58%". Nil when the progress is unknown.
    var progressLabel: String? {
        progress?.formatted(.percent.precision(.fractionLength(0)))
    }
}

/// The page numbers as typed. An empty field means unknown.
struct PageEntry: Equatable {
    var currentText: String
    var countText: String

    init(currentPage: Int?, pageCount: Int?) {
        currentText = currentPage.map(String.init) ?? ""
        countText = pageCount.map(String.init) ?? ""
    }

    var currentPage: Int? { Self.number(currentText) }
    var pageCount: Int? { Self.number(countText) }

    /// Why this can't be saved, or nil when it can.
    var problem: String? {
        if !Self.isBlank(currentText), currentPage == nil { return "Enter the current page as a whole number." }
        if !Self.isBlank(countText), (pageCount ?? 0) < 1 { return "Enter a page count of 1 or more." }
        if let currentPage, let pageCount, currentPage > pageCount {
            return "Page \(currentPage) is past the last page. Change the current page or the page count."
        }
        return nil
    }

    private static func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }

    /// Accepts digits from any keyboard, such as Arabic numerals. Rejects anything else.
    private static func number(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.compactMap(\.wholeNumberValue)
        guard !digits.isEmpty, digits.count == trimmed.count, digits.count <= 6 else { return nil }
        return digits.reduce(0) { $0 * 10 + $1 }
    }
}
