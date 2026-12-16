import Foundation
import SwiftData

/// Unsaved edits to a note, so Cancel leaves the note untouched.
struct NoteDraft {
    struct Point: Identifiable {
        let id = UUID()
        var text: String
    }

    var title: String
    var points: [Point]

    init(note: SessionNote) {
        title = note.title
        points = note.points.map { Point(text: $0) }
    }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Points with blank ones dropped.
    var trimmedPoints: [String] {
        points
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var canSave: Bool { !trimmedTitle.isEmpty }

    func hasChanges(from note: SessionNote) -> Bool {
        title != note.title || trimmedPoints != note.points
    }
}

extension ModelContext {
    func save(_ draft: NoteDraft, to note: SessionNote) throws {
        note.title = draft.trimmedTitle
        note.points = draft.trimmedPoints
        try saveOrRollBack()
    }

    /// Deletes the note, then its recording. The recording is kept if the note can't be deleted.
    func deleteNote(_ note: SessionNote) throws {
        let audioFileName = note.audioFileName
        delete(note)
        try saveOrRollBack()
        if let audioFileName { VoiceNoteStore.delete(audioFileName) }
    }

    private func saveOrRollBack() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
