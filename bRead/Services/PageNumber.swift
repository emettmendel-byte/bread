import Foundation

/// Reading, checking and recognizing page numbers.
nonisolated enum PageNumber {
    private static let maxDigits = 5

    // MARK: Typing

    /// Keeps only what can be part of a page number: digits, five at most.
    /// Leading zeros stay, so typing is never rewritten under the reader's fingers.
    static func sanitized(_ input: String) -> String {
        input.compactMap(\.wholeNumberValue)
            .filter { (0...9).contains($0) }
            .prefix(maxDigits)
            .map(String.init)
            .joined()
    }

    /// Nil when there is no number, or it is zero.
    static func parse(_ input: String) -> Int? {
        Int(sanitized(input)).flatMap { $0 > 0 ? $0 : nil }
    }

    // MARK: Checking

    /// A reason to look at the number again. Never a reason to refuse it.
    enum Warning: Equatable {
        case beforeStart(Int)
        case pastEnd(Int)

        var message: String {
            switch self {
            case .beforeStart(let start): "That's before page \(start), where you started."
            case .pastEnd(let count): "This book is listed with \(count) pages. Your edition may differ."
            }
        }
    }

    static func warning(for page: Int, startPage: Int?, pageCount: Int?) -> Warning? {
        if let startPage, page < startPage { return .beforeStart(startPage) }
        if let pageCount, pageCount > 0, page > pageCount { return .pastEnd(pageCount) }
        return nil
    }

    // MARK: Recognizing

    /// A line of text seen by the camera.
    struct Line: Equatable {
        var text: String
        /// Vertical position in the camera view: 0 is the top, 1 the bottom.
        var y: Double
    }

    /// Likely page numbers, best first. Numbers inside running text, such as years, are ignored.
    static func candidates(in lines: [Line], startPage: Int?, pageCount: Int?) -> [Int] {
        var scores: [Int: Double] = [:]
        for line in lines {
            guard let (page, layoutScore) = pageNumber(in: line.text) else { continue }
            var score = layoutScore
            if warning(for: page, startPage: startPage, pageCount: pageCount) == nil { score += 4 }
            // Page numbers sit near the top or bottom of the page.
            score += min(abs(line.y - 0.5) * 2, 1)
            scores[page] = max(scores[page] ?? 0, score)
        }
        // On a tie, the page closest to where the reader started is the likeliest.
        let origin = startPage ?? 0
        return scores.keys.sorted { a, b in
            if scores[a] != scores[b] { return scores[a]! > scores[b]! }
            let (distanceA, distanceB) = (abs(a - origin), abs(b - origin))
            return distanceA != distanceB ? distanceA < distanceB : a < b
        }
    }

    /// The page number a single line shows, scored by how much the line looks like one.
    private static func pageNumber(in text: String) -> (page: Int, score: Double)? {
        // Splits on spaces and separators, but keeps "1,234" and "3.5" whole so they are not mistaken for pages.
        let words = text
            .split { $0.isWhitespace || "|•·—–-".contains($0) }
            .map { $0.trimmingCharacters(in: .punctuationCharacters).lowercased() }
            .filter { !$0.isEmpty }

        // "Page 231", "p. 231 of 658"
        if let label = words.firstIndex(where: { ["page", "p", "pg"].contains($0) }),
           words.count <= 5, label + 1 < words.count, let page = number(words[label + 1]) {
            return (page, 3)
        }
        // "231"
        if words.count == 1, let page = number(words[0]) { return (page, 3) }
        // A running head: "231 Frank Herbert" or "Dune 231", but not "Chapter 12".
        guard (2...6).contains(words.count) else { return nil }
        if let page = number(words[0]) { return (page, 1) }
        let headings: Set = ["chapter", "part", "book", "volume", "vol", "section", "act", "scene"]
        if let page = number(words[words.count - 1]), !headings.contains(words[words.count - 2]) {
            return (page, 1)
        }
        return nil
    }

    private static func number(_ word: String) -> Int? {
        guard word.count <= maxDigits, word.allSatisfy(\.isNumber), let page = parse(word),
              String(page).count == word.count else { return nil }
        return page
    }
}
