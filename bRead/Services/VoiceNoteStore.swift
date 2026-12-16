import Foundation

/// Where voice note recordings live on disk. Only the file name is saved in SwiftData,
/// because the app's container path can change between installs.
nonisolated enum VoiceNoteStore {
    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "VoiceNotes", directoryHint: .isDirectory)
    }

    static func url(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    /// A URL to record a new voice note to. Creates the folder if needed.
    static func newRecordingURL() throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return url(for: "\(UUID().uuidString).m4a")
    }

    static func delete(_ fileName: String) {
        try? FileManager.default.removeItem(at: url(for: fileName))
    }
}
