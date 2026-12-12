import Foundation
import Testing
@testable import bRead

struct ISBNTests {
    @Test(arguments: [
        "9780441013593", // Dune
        "9781250301697", // 978 prefix
        "9791032305690", // 979 prefix, not music
    ])
    func acceptsBookBarcodes(_ payload: String) {
        #expect(ISBN.fromBarcode(payload) == payload)
    }

    @Test(arguments: [
        "9780441013594", // bad check digit
        "0012345678905", // valid EAN-13 but not a book (UPC)
        "9790000000001", // 979-0 is sheet music (ISMN)
        "978044101359",  // too short
        "",
    ])
    func rejectsOtherBarcodes(_ payload: String) {
        #expect(ISBN.fromBarcode(payload) == nil)
    }

    @Test func ignoresSeparators() {
        #expect(ISBN.fromBarcode("978-0-441-01359-3") == "9780441013593")
    }

    @Test func isbnLookupURL() throws {
        let url = try #require(OpenLibrary.isbnURL("9780441013593"))
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(items.first { $0.name == "isbn" }?.value == "9780441013593")
        #expect(items.first { $0.name == "limit" }?.value == "1")
    }

    @MainActor
    @Test func scannedISBNIsKept() {
        let result = BookSearchResult(key: "/works/OL893414W", title: "Dune", isbns: ["9789606232237"])
        let book = Book(result: result, isbn: "9780441013593")
        #expect(book.isbn == "9780441013593")
    }
}
