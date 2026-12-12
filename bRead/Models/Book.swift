import Foundation
import SwiftData

enum ReadingStatus: String, Codable, CaseIterable {
    case reading
    case finished
}

@Model
final class Book {
    /// Open Library work key, e.g. "/works/OL45804W". Identifies the book across editions.
    @Attribute(.unique) var openLibraryKey: String
    var title: String
    var authors: [String]
    var firstPublishYear: Int?
    var coverID: Int?
    var isbn: String?
    var pageCount: Int?
    /// Stored as a raw string so `#Predicate` can filter on it.
    var statusRaw: String
    var addedAt: Date
    var finishedAt: Date?

    init(
        openLibraryKey: String,
        title: String,
        authors: [String],
        firstPublishYear: Int? = nil,
        coverID: Int? = nil,
        isbn: String? = nil,
        pageCount: Int? = nil,
        status: ReadingStatus = .reading,
        addedAt: Date = .now
    ) {
        self.openLibraryKey = openLibraryKey
        self.title = title
        self.authors = authors
        self.firstPublishYear = firstPublishYear
        self.coverID = coverID
        self.isbn = isbn
        self.pageCount = pageCount
        self.statusRaw = status.rawValue
        self.addedAt = addedAt
        self.finishedAt = status == .finished ? addedAt : nil
    }

    var status: ReadingStatus {
        get { ReadingStatus(rawValue: statusRaw) ?? .reading }
        set {
            statusRaw = newValue.rawValue
            finishedAt = newValue == .finished ? .now : nil
        }
    }

    var authorLine: String {
        authors.isEmpty ? "Unknown author" : authors.formatted(.list(type: .and))
    }
}

extension Book {
    /// A new Currently Reading book from an Open Library search result.
    /// Pass `isbn` when it is known exactly, such as from a scanned barcode.
    convenience init(result: BookSearchResult, isbn: String? = nil) {
        self.init(
            openLibraryKey: result.key,
            title: result.title,
            authors: result.authorNames,
            firstPublishYear: result.firstPublishYear,
            coverID: result.coverID,
            isbn: isbn ?? result.preferredISBN,
            pageCount: result.pageCount
        )
    }
}
