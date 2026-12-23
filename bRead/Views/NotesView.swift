import SwiftData
import SwiftUI

/// The Notes tab: every session note, newest first, with search.
struct NotesView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \SessionNote.createdAt, order: .reverse) private var notes: [SessionNote]
    @Query(filter: #Predicate<ReadingSession> { $0.endedAt != nil }, sort: \ReadingSession.startedAt, order: .reverse)
    private var endedSessions: [ReadingSession]

    @State private var query = ""
    /// Refreshed when the app comes back, so This Week stays right across days.
    @State private var now = Date.now
    @State private var deleteCount = 0
    @State private var reflecting: ReadingSession?

    /// Recent sessions that ended without a note, such as when Reflect was skipped.
    private var unreflected: [ReadingSession] {
        guard query.isEmpty else { return [] }
        return endedSessions.filter { $0.canReflectLater(now: now) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if notes.isEmpty, unreflected.isEmpty {
                    ContentUnavailableView(
                        "No notes yet",
                        systemImage: "note.text",
                        description: Text("Notes appear here after you finish a reading session and record your thoughts.")
                    )
                } else {
                    noteList
                }
            }
            .navigationTitle("Notes")
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search notes"
            )
            .navigationDestination(for: SessionNote.self) { NoteDetailView(note: $0) }
            .sheet(item: $reflecting) { ReflectView(session: $0) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
    }

    private var noteList: some View {
        let sections = NoteSection.group(notes.filter { $0.matches(query) }, now: now)
        return List {
            if !unreflected.isEmpty {
                Section {
                    ForEach(unreflected) { session in
                        UnreflectedRow(session: session, now: now) { reflecting = session }
                    }
                } header: {
                    Text("Not Reflected Yet")
                } footer: {
                    Text("Sessions from the last \(ReadingSession.reflectLaterDays) days without a note.")
                }
                .headerProminence(.increased)
            }
            ForEach(sections) { section in
                Section(section.title) {
                    ForEach(section.notes) { note in
                        NoteRow(note: note, now: now) { deleteCount += 1 }
                    }
                }
                .headerProminence(.increased)
            }
        }
        .listStyle(.insetGrouped)
        .sensoryFeedback(.impact(weight: .light), trigger: deleteCount)
        .overlay {
            if sections.isEmpty, !query.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }
}

/// An ended session without a note. Tapping it opens Reflect.
private struct UnreflectedRow: View {
    let session: ReadingSession
    let now: Date
    let reflect: () -> Void

    var body: some View {
        Button(action: reflect) {
            HStack(spacing: 12) {
                BookCover(coverID: session.book?.coverID, width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.book?.title ?? "Unknown book")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(LibraryShelf.lastReadLine(for: session, now: now))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("Reflect")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        // A List tints a button's whole label; only "Reflect" should be in the accent color.
        .tint(.primary)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Record or type your thoughts about this session")
    }
}

extension ReadingSession {
    static let reflectLaterDays = 14

    /// True for a session that ended recently without a note. Sessions under a minute are left
    /// out: they were most likely started by mistake.
    func canReflectLater(now: Date = .now) -> Bool {
        guard let endedAt, note == nil, book != nil, duration() >= 60 else { return false }
        return now.timeIntervalSince(endedAt) <= Double(Self.reflectLaterDays) * 24 * 60 * 60
    }
}

private struct NoteRow: View {
    let note: SessionNote
    let now: Date
    let onDelete: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isConfirmingDelete = false
    @State private var deleteFailed = false

    var body: some View {
        NavigationLink(value: note) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    titleAndBook
                    day
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    BookCover(coverID: note.book?.coverID, width: 30)
                    titleAndBook
                        .frame(maxWidth: .infinity, alignment: .leading)
                    day
                }
            }
        }
        .accessibilityElement(children: .combine)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // No destructive role: the row must stay until the delete is confirmed.
            Button("Delete", systemImage: "trash") { isConfirmingDelete = true }
                .tint(.red)
        }
        .deleteNoteConfirmation(isPresented: $isConfirmingDelete, hasRecording: note.audioFileName != nil) {
            do {
                try withAnimation(.bread) { try context.deleteNote(note) }
                onDelete()
            } catch {
                deleteFailed = true
            }
        }
        .alert("Couldn't delete the note", isPresented: $deleteFailed) {} message: {
            Text("Your note is still here. Try again.")
        }
    }

    private var titleAndBook: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(note.displayTitle)
                .font(.headline)
            if let detail = note.bookAndPages {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var day: some View {
        Text(note.dayText(now: now))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityLabel(note.fullDateText(now: now))
    }
}

extension View {
    func deleteNoteConfirmation(
        isPresented: Binding<Bool>,
        hasRecording: Bool,
        onDelete: @escaping () -> Void
    ) -> some View {
        confirmationDialog("Delete this note?", isPresented: isPresented, titleVisibility: .visible) {
            Button("Delete Note", role: .destructive, action: onDelete)
        } message: {
            Text(hasRecording
                ? "This also deletes the voice recording. You can't undo this."
                : "You can't undo this.")
        }
    }
}

#if DEBUG
#Preview("With notes") {
    NotesView()
        .modelContainer(PreviewData.container())
}

#Preview("Empty") {
    NotesView()
        .modelContainer(for: [Book.self, ReadingSession.self, SessionNote.self], inMemory: true)
}
#endif
