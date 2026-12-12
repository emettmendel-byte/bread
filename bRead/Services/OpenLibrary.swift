import Foundation

/// One work from Open Library's search API (https://openlibrary.org/dev/docs/api/search).
nonisolated struct BookSearchResult: Decodable, Identifiable, Hashable, Sendable {
    let key: String
    let title: String
    let authorNames: [String]
    let firstPublishYear: Int?
    let coverID: Int?
    let isbns: [String]
    let pageCount: Int?

    var id: String { key }

    /// ISBN-13 when there is one, since that is what book barcodes encode.
    var preferredISBN: String? {
        isbns.first { $0.count == 13 } ?? isbns.first
    }

    var authorLine: String {
        authorNames.isEmpty ? "Unknown author" : authorNames.formatted(.list(type: .and))
    }

    enum CodingKeys: String, CodingKey {
        case key, title
        case authorNames = "author_name"
        case firstPublishYear = "first_publish_year"
        case coverID = "cover_i"
        case isbns = "isbn"
        case pageCount = "number_of_pages_median"
    }

    init(
        key: String,
        title: String,
        authorNames: [String] = [],
        firstPublishYear: Int? = nil,
        coverID: Int? = nil,
        isbns: [String] = [],
        pageCount: Int? = nil
    ) {
        self.key = key
        self.title = title
        self.authorNames = authorNames
        self.firstPublishYear = firstPublishYear
        self.coverID = coverID
        self.isbns = isbns
        self.pageCount = pageCount
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decode(String.self, forKey: .key)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Untitled"
        authorNames = try c.decodeIfPresent([String].self, forKey: .authorNames) ?? []
        firstPublishYear = try c.decodeIfPresent(Int.self, forKey: .firstPublishYear)
        coverID = try c.decodeIfPresent(Int.self, forKey: .coverID)
        isbns = try c.decodeIfPresent([String].self, forKey: .isbns) ?? []
        pageCount = try c.decodeIfPresent(Int.self, forKey: .pageCount)
    }
}

nonisolated struct OpenLibrarySearchResponse: Decodable, Sendable {
    let docs: [BookSearchResult]
}

nonisolated enum OpenLibrary {
    enum CoverSize: String {
        case small = "S", medium = "M", large = "L"
    }

    /// Open Library asks clients to identify themselves.
    static let userAgent = "bRead/0.1 (iOS)"

    static let searchFields = "key,title,author_name,first_publish_year,cover_i,isbn,number_of_pages_median"

    static func searchURL(query: String, limit: Int = 20) -> URL? {
        var components = URLComponents(string: "https://openlibrary.org/search.json")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "fields", value: searchFields),
            URLQueryItem(name: "limit", value: String(limit)),
        ]
        return components?.url
    }

    static func isbnURL(_ isbn: String) -> URL? {
        var components = URLComponents(string: "https://openlibrary.org/search.json")
        components?.queryItems = [
            URLQueryItem(name: "isbn", value: isbn),
            URLQueryItem(name: "fields", value: searchFields),
            URLQueryItem(name: "limit", value: "1"),
        ]
        return components?.url
    }

    /// `default=false` makes Open Library return 404 instead of a blank image, so the app shows its own placeholder.
    static func coverURL(id: Int, size: CoverSize = .medium) -> URL {
        URL(string: "https://covers.openlibrary.org/b/id/\(id)-\(size.rawValue).jpg?default=false")!
    }

    static func decodeSearch(_ data: Data) throws -> [BookSearchResult] {
        try JSONDecoder().decode(OpenLibrarySearchResponse.self, from: data).docs
    }

    static func search(_ query: String, session: URLSession = .shared) async throws -> [BookSearchResult] {
        guard let url = searchURL(query: query) else { throw URLError(.badURL) }
        return try await fetch(url, session: session)
    }

    /// The book with this ISBN, or nil if Open Library doesn't know it.
    static func lookup(isbn: String, session: URLSession = .shared) async throws -> BookSearchResult? {
        guard let url = isbnURL(isbn) else { throw URLError(.badURL) }
        return try await fetch(url, session: session).first
    }

    private static func fetch(_ url: URL, session: URLSession) async throws -> [BookSearchResult] {
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return try decodeSearch(data)
    }
}
