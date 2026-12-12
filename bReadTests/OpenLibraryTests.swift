import Foundation
import Testing
@testable import bRead

struct OpenLibraryTests {
    @Test func decodesSearchResults() throws {
        let json = """
        {
          "numFound": 2,
          "docs": [
            {
              "key": "/works/OL893415W",
              "title": "Dune",
              "author_name": ["Frank Herbert"],
              "first_publish_year": 1965,
              "cover_i": 11481354,
              "isbn": ["0441013597", "9780441013593"],
              "number_of_pages_median": 604
            },
            { "key": "/works/OL1W" }
          ]
        }
        """
        let results = try OpenLibrary.decodeSearch(Data(json.utf8))

        #expect(results.count == 2)
        let dune = results[0]
        #expect(dune.title == "Dune")
        #expect(dune.authorNames == ["Frank Herbert"])
        #expect(dune.firstPublishYear == 1965)
        #expect(dune.coverID == 11481354)
        #expect(dune.pageCount == 604)
        #expect(dune.preferredISBN == "9780441013593")

        let sparse = results[1]
        #expect(sparse.title == "Untitled")
        #expect(sparse.authorNames.isEmpty)
        #expect(sparse.authorLine == "Unknown author")
        #expect(sparse.preferredISBN == nil)
    }

    @Test func searchURLEncodesQuery() throws {
        let url = try #require(OpenLibrary.searchURL(query: "the left hand of darkness"))
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)

        #expect(url.host() == "openlibrary.org")
        #expect(items.first { $0.name == "q" }?.value == "the left hand of darkness")
        #expect(items.first { $0.name == "limit" }?.value == "20")
        #expect(url.absoluteString.contains("the%20left%20hand"))
    }

    @Test func coverURL() {
        #expect(
            OpenLibrary.coverURL(id: 42, size: .large).absoluteString
                == "https://covers.openlibrary.org/b/id/42-L.jpg?default=false"
        )
    }
}

@MainActor
struct BookTests {
    @Test func newBookFromResultIsCurrentlyReading() {
        let result = BookSearchResult(
            key: "/works/OL893415W",
            title: "Dune",
            authorNames: ["Frank Herbert"],
            isbns: ["9780441013593"]
        )
        let book = Book(result: result)

        #expect(book.status == .reading)
        #expect(book.finishedAt == nil)
        #expect(book.isbn == "9780441013593")
    }

    @Test func finishingSetsAndClearsFinishedDate() {
        let book = Book(openLibraryKey: "/works/OL1W", title: "A", authors: [])

        book.status = .finished
        #expect(book.statusRaw == "finished")
        #expect(book.finishedAt != nil)

        book.status = .reading
        #expect(book.finishedAt == nil)
    }
}
