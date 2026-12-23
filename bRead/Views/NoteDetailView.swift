import SwiftData
import SwiftUI

/// One session note: the reader's points, the session, the recording and the transcript.
struct NoteDetailView: View {
    let note: SessionNote

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var redoing: ReadingSession?
    @State private var isConfirmingDelete = false
    @State private var deleteFailed = false
    @State private var deleteCount = 0

    var body: some View {
        Group {
            // A deleted note's properties can't be read. It can be deleted from under this
            // screen too, by removing its book in the Library.
            if note.modelContext == nil || note.isDeleted {
                ContentUnavailableView("Note deleted", systemImage: "note.text")
            } else {
                content
            }
        }
        .navigationTitle("Note")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: .title)
        .sensoryFeedback(.impact(weight: .light), trigger: deleteCount)
    }

    private var content: some View {
        List {
            header
            thoughts
            session
            transcript
        }
        .listStyle(.insetGrouped)
        .headerProminence(.increased)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { menu }
        }
        .sheet(isPresented: $isEditing) { NoteEditView(note: note) }
        .sheet(item: $redoing) { session in
            ReflectView(session: session, redoing: note)
        }
        .alert("Couldn't delete the note", isPresented: $deleteFailed) {} message: {
            Text("Your note is still here. Try again.")
        }
    }

    private var menu: some View {
        Menu("More", systemImage: "ellipsis") {
            ShareLink(
                item: note.shareText(),
                subject: Text(note.displayTitle),
                preview: SharePreview(note.displayTitle)
            )
            Button("Edit", systemImage: "pencil") { isEditing = true }
            if let session = note.session, !session.isActive {
                Button("Redo Note", systemImage: "arrow.counterclockwise") { redoing = session }
            }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
        .deleteNoteConfirmation(isPresented: $isConfirmingDelete, hasRecording: note.audioFileName != nil) {
            delete()
        }
    }

    private var header: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(note.fullDateText())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(note.displayTitle)
                    .font(.title.bold())
                    .fontDesign(.serif)
                    .accessibilityAddTraits(.isHeader)
                if let book = note.book {
                    Text(book.authors.isEmpty ? book.title : "\(book.title), \(book.authorLine)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .textSelection(.enabled)
            .listRowBackground(Color.clear)
            .listRowInsets(.vertical, 0)
        }
    }

    private var thoughts: some View {
        Section {
            if note.points.isEmpty {
                Text("No written thoughts in this note.")
                    .foregroundStyle(.secondary)
            } else {
                // Points are plain strings that can repeat, and these rows hold no state.
                ForEach(Array(note.points.enumerated()), id: \.offset) { _, point in
                    Text(point)
                        .textSelection(.enabled)
                }
            }
        } header: {
            Text("Your Thoughts")
        } footer: {
            if !note.points.isEmpty {
                Text("Written from your \(note.audioFileName == nil ? "own words" : "voice note"), not from the book.")
            }
        }
    }

    @ViewBuilder
    private var session: some View {
        let endedSession = note.session.flatMap { $0.isActive ? nil : $0 }
        if endedSession != nil || note.pageRange != nil || note.audioURL != nil {
            Section(note.session == nil ? "Recording" : "Session") {
                if let endedSession {
                    LabeledContent("Time read", value: Self.readingTime(endedSession.duration()))
                }
                if let pages = note.pageRange {
                    LabeledContent("Pages") {
                        Text(pages.pageText)
                            .monospacedDigit()
                            .accessibilityLabel(pages.count == 1
                                ? "\(pages.lowerBound)"
                                : "\(pages.lowerBound) to \(pages.upperBound)")
                    }
                }
                if let url = note.audioURL {
                    VoiceNoteRow(url: url, savedDuration: note.audioSeconds)
                }
            }
        }
    }

    @ViewBuilder
    private var transcript: some View {
        if !note.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Section(note.audioFileName == nil ? "In Your Words" : "Transcript") {
                Text(note.transcript)
                    .textSelection(.enabled)
            }
        }
    }

    /// "24 min", "1 hr, 5 min", or seconds for a session under a minute.
    private static func readingTime(_ seconds: TimeInterval) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.hours, .minutes]
        return Duration.seconds(seconds).formatted(.units(
            allowed: units,
            width: .abbreviated,
            fractionalPart: .hide(rounded: .down)
        ))
    }

    private func delete() {
        do {
            try context.deleteNote(note)
            deleteCount += 1
            dismiss()
        } catch {
            deleteFailed = true
        }
    }
}

#if DEBUG
#Preview {
    let container = PreviewData.container()
    let note = try! container.mainContext.fetch(FetchDescriptor<SessionNote>())[0]
    NavigationStack {
        NoteDetailView(note: note)
    }
    .modelContainer(container)
}
#endif
