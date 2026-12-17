import Foundation

/// Decides when two records are the same book.
nonisolated enum BookMatching {
    /// The ISBN-13 for an ISBN-10 or ISBN-13 in any punctuation, such as Goodreads' `="0441013597"`.
    /// Nil when it isn't a valid ISBN.
    static func isbn13(_ raw: String) -> String? {
        let characters = raw.uppercased().filter { ("0"..."9").contains($0) || $0 == "X" }
        if characters.count == 13 { return ISBN.fromBarcode(characters) }
        guard characters.count == 10 else { return nil }

        var sum = 0
        for (offset, character) in characters.enumerated() {
            guard let value = character == "X" ? (offset == 9 ? 10 : nil) : character.wholeNumberValue
            else { return nil }
            sum += value * (10 - offset)
        }
        guard sum.isMultiple(of: 11) else { return nil }

        let stem = "978" + characters.prefix(9)
        return (0...9).lazy.map { stem + String($0) }.first(where: ISBN.isValidEAN13)
    }

    /// Lowercased words without accents, punctuation or Goodreads' series suffix: "(The Locked Tomb, #1)".
    static func normalizedTitle(_ title: String) -> String {
        normalize(title.replacing(/\s*\([^()]*#[^()]*\)\s*$/, with: ""))
    }

    static func normalize(_ text: String) -> String {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US"))
            .replacing("&", with: " and ")
            .replacing(/['’]/, with: "")
            .split { !$0.isLetter && !$0.isNumber }
            .joined(separator: " ")
    }

    /// "Ursula K. Le Guin" → "guin". Enough to compare, since initials and middle names vary by source.
    static func surname(_ author: String) -> String? {
        let suffixes: Set<Substring> = ["jr", "sr", "ii", "iii", "iv", "phd", "md"]
        let words = normalize(author).split(separator: " ")
        return (words.last { !suffixes.contains($0) } ?? words.last).map(String.init)
    }

    /// Identifies a book by title and first author. Nil without both: a title alone is not enough.
    static func titleKey(title: String, authors: [String]) -> String? {
        let title = normalizedTitle(title)
        guard !title.isEmpty, let author = authors.first.flatMap(surname) else { return nil }
        return "\(title)|\(author)"
    }

    /// The search result that really is this book. Open Library always returns its best guess,
    /// so the title and an author must both agree.
    static func bestMatch(for book: ImportedBook, in results: [BookSearchResult]) -> BookSearchResult? {
        guard let author = book.authors.first.flatMap(surname) else { return nil }
        let sameAuthor = results.filter { $0.authorNames.contains { surname($0) == author } }
        let title = normalizedTitle(book.title)
        guard !title.isEmpty else { return nil }

        if let exact = sameAuthor.first(where: { normalizedTitle($0.title) == title }) { return exact }
        // Open Library often leaves the subtitle out of the title.
        guard let colon = book.title.firstIndex(of: ":") else { return nil }
        let mainTitle = normalizedTitle(String(book.title[..<colon]))
        return sameAuthor.first { normalizedTitle($0.title) == mainTitle }
    }
}
