import Foundation
import SwiftData

/// A dated note written from the reader's own voice note, never from the book's text.
@Model
final class SessionNote {
    @Attribute(.unique) var id: UUID
    var session: ReadingSession?
    var createdAt: Date
    var title: String
    /// The reader's thoughts, one short sentence each.
    var points: [String]
    /// What the reader said, word for word.
    var transcript: String
    /// File name inside `VoiceNoteStore.directory`. Nil when there is no recording.
    var audioFileName: String?
    var audioSeconds: Double?

    init(
        session: ReadingSession? = nil,
        title: String,
        points: [String],
        transcript: String,
        audioFileName: String? = nil,
        audioSeconds: Double? = nil,
        createdAt: Date = .now
    ) {
        self.id = UUID()
        self.session = session
        self.title = title
        self.points = points
        self.transcript = transcript
        self.audioFileName = audioFileName
        self.audioSeconds = audioSeconds
        self.createdAt = createdAt
    }

    var book: Book? { session?.book }
    var audioURL: URL? { audioFileName.map(VoiceNoteStore.url(for:)) }
}
