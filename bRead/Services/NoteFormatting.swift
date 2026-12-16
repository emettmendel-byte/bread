import Foundation

/// One heading in the Notes list and the notes under it.
struct NoteSection: Identifiable {
    enum ID: Hashable {
        case thisWeek
        case month(year: Int, month: Int)
    }

    let id: ID
    let title: String
    var notes: [SessionNote]

    /// Groups notes into This Week, then by month, newest first.
    /// Months outside the current year include the year.
    static func group(_ notes: [SessionNote], now: Date = .now, calendar: Calendar = .current) -> [NoteSection] {
        var sections: [NoteSection] = []
        var indexes: [ID: Int] = [:]
        for note in notes.sorted(by: { $0.createdAt > $1.createdAt }) {
            let id = sectionID(for: note.createdAt, now: now, calendar: calendar)
            if let index = indexes[id] {
                sections[index].notes.append(note)
            } else {
                indexes[id] = sections.count
                let title = title(for: id, date: note.createdAt, now: now, calendar: calendar)
                sections.append(NoteSection(id: id, title: title, notes: [note]))
            }
        }
        return sections
    }

    private static func sectionID(for date: Date, now: Date, calendar: Calendar) -> ID {
        // Compares whole weeks, so a week that spans New Year stays together.
        if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) { return .thisWeek }
        let parts = calendar.dateComponents([.year, .month], from: date)
        return .month(year: parts.year ?? 0, month: parts.month ?? 0)
    }

    private static func title(for id: ID, date: Date, now: Date, calendar: Calendar) -> String {
        guard id != .thisWeek else { return "This Week" }
        let month = calendar.dateStyle.month(.wide)
        let isThisYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        return date.formatted(isThisYear ? month : month.year())
    }
}

extension SessionNote {
    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled note" : trimmed
    }

    /// The session's pages. Nil unless both ends are known and in order.
    var pageRange: ClosedRange<Int>? {
        guard let start = session?.startPage, let end = session?.endPage, start <= end else { return nil }
        return start...end
    }

    /// "Dune, pages 212–231", or just the title when the pages aren't known.
    var bookAndPages: String? {
        guard let book else { return nil }
        guard let pageRange else { return book.title }
        return "\(book.title), \(pageRange.count == 1 ? "page" : "pages") \(pageRange.pageText)"
    }

    /// "Thu" for this week's notes, "Nov 28" for older ones.
    func dayText(now: Date = .now, calendar: Calendar = .current) -> String {
        let style = calendar.dateStyle
        let isThisWeek = calendar.isDate(createdAt, equalTo: now, toGranularity: .weekOfYear)
        return createdAt.formatted(isThisWeek ? style.weekday(.abbreviated) : style.month(.abbreviated).day())
    }

    /// "Thursday, December 10", with the year when it isn't this one.
    func fullDateText(now: Date = .now, calendar: Calendar = .current) -> String {
        let style = calendar.dateStyle.weekday(.wide).month(.wide).day()
        let isThisYear = calendar.isDate(createdAt, equalTo: now, toGranularity: .year)
        return createdAt.formatted(isThisYear ? style : style.year())
    }

    /// True when every word of `query` appears somewhere in the note or its book,
    /// ignoring case and accents. A blank query matches everything.
    func matches(_ query: String) -> Bool {
        let text = ([title, transcript, book?.title ?? ""] + points + (book?.authors ?? []))
            .joined(separator: "\n")
            .searchFolded
        return query.searchFolded
            .split(whereSeparator: \.isWhitespace)
            .allSatisfy { text.contains($0) }
    }

    /// Plain text for sharing. Uses the transcript only when there are no points.
    func shareText(calendar: Calendar = .current) -> String {
        var heading = [displayTitle]
        if let book {
            var line = book.title
            if !book.authors.isEmpty { line += " by \(book.authorLine)" }
            if let pageRange {
                line += ", \(pageRange.count == 1 ? "page" : "pages") \(pageRange.pageText)"
            }
            heading.append(line)
        }
        heading.append(createdAt.formatted(calendar.dateStyle.month(.wide).day().year()))

        let body = points.isEmpty
            ? transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            : points.map { "• \($0)" }.joined(separator: "\n")
        return [heading.joined(separator: "\n"), body]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }
}

nonisolated extension ClosedRange<Int> {
    /// "212–231", or "212" for a single page.
    var pageText: String {
        lowerBound == upperBound ? "\(lowerBound)" : "\(lowerBound)–\(upperBound)"
    }
}

nonisolated private extension Calendar {
    /// An empty style that uses this calendar's locale and time zone.
    var dateStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale ?? .current, calendar: self, timeZone: timeZone)
    }
}

nonisolated private extension String {
    /// Also straightens curly apostrophes, which the keyboard and transcripts use inconsistently.
    var searchFolded: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "\u{2019}", with: "'")
    }
}
