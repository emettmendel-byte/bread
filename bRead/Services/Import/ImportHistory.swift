import Foundation

/// Remembers which library book each export row became. Without it, a row with no ISBN whose title
/// differs from Open Library's would look new the next time the same file is imported.
struct ImportHistory {
    private static let key = "importedBookKeys"
    private let defaults: UserDefaults
    private var bookKeys: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        bookKeys = defaults.dictionary(forKey: Self.key) as? [String: String] ?? [:]
    }

    /// The `openLibraryKey` this row was saved under. That book may have been removed since.
    func bookKey(for sourceKey: String) -> String? { bookKeys[sourceKey] }

    mutating func record(_ sourceKey: String, as bookKey: String) {
        bookKeys[sourceKey] = bookKey
        defaults.set(bookKeys, forKey: Self.key)
    }
}
