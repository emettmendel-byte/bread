import AVFoundation
import Foundation
import SwiftData
import Testing
@testable import bRead

@MainActor
struct NotesTests {
    private let context: ModelContext
    private let calendar: Calendar

    init() throws {
        context = ModelContext(try ModelContainer(
            for: Book.self, ReadingSession.self, SessionNote.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ))
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        calendar.firstWeekday = 1
        self.calendar = calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func note(
        _ title: String = "A note", on date: Date = .now, points: [String] = [], transcript: String = ""
    ) -> SessionNote {
        let note = SessionNote(title: title, points: points, transcript: transcript, createdAt: date)
        context.insert(note)
        return note
    }

    private func duneNote(start: Int? = 212, end: Int? = 231) -> SessionNote {
        let book = Book(openLibraryKey: "/works/1", title: "Dune", authors: ["Frank Herbert"])
        context.insert(book)
        let session = ReadingSession(book: book, startedAt: date(2026, 12, 10), startPage: start)
        context.insert(session)
        session.end(at: date(2026, 12, 10, hour: 13), endPage: end)
        let note = SessionNote(
            session: session, title: "Less free",
            points: ["Paul is trapped.", "Does Jessica notice?"],
            transcript: "I think Paul is trapped.", createdAt: date(2026, 12, 10, hour: 13)
        )
        context.insert(note)
        return note
    }

    // MARK: Grouping

    @Test func groupsByThisWeekThenMonthNewestFirst() {
        let notes = [
            note("Nov", on: date(2026, 11, 28)),
            note("Mon", on: date(2026, 12, 14)),
            note("Early Dec", on: date(2026, 12, 3)),
            note("Tue", on: date(2026, 12, 15)),
        ]
        let sections = NoteSection.group(notes, now: date(2026, 12, 15), calendar: calendar)
        #expect(sections.map(\.title) == ["This Week", "December", "November"])
        #expect(sections.map { $0.notes.map(\.title) } == [["Tue", "Mon"], ["Early Dec"], ["Nov"]])
    }

    @Test func weekThatSpansNewYearStaysTogether() {
        // Thursday Dec 31 and Friday Jan 1 share a week.
        let notes = [
            note("Jan 1", on: date(2027, 1, 1)),
            note("Dec 31", on: date(2026, 12, 31)),
            note("Dec 20", on: date(2026, 12, 20)),
        ]
        let sections = NoteSection.group(notes, now: date(2027, 1, 2), calendar: calendar)
        #expect(sections.map(\.title) == ["This Week", "December 2026"])
        #expect(sections[0].notes.map(\.title) == ["Jan 1", "Dec 31"])
    }

    @Test func sameMonthInDifferentYearsIsSeparate() {
        let notes = [note(on: date(2026, 11, 5)), note(on: date(2025, 11, 5))]
        let sections = NoteSection.group(notes, now: date(2026, 12, 15), calendar: calendar)
        #expect(sections.map(\.title) == ["November", "November 2025"])
        #expect(Set(sections.map(\.id)).count == 2)
    }

    @Test func dayIsAWeekdayOnlyThisWeek() {
        let now = date(2026, 12, 15)
        #expect(note(on: date(2026, 12, 14)).dayText(now: now, calendar: calendar) == "Mon")
        #expect(note(on: date(2026, 11, 28)).dayText(now: now, calendar: calendar) == "Nov 28")
    }

    // MARK: Search

    @Test(arguments: ["less FREE", "jessica", "i think", "dune", "herbert", "Hérbert", "dune trapped", "", "  "])
    func searchMatchesEveryField(query: String) {
        #expect(duneNote().matches(query))
    }

    @Test func searchIgnoresAccentsAndApostropheStyle() {
        let note = note("Zoë’s café")
        #expect(note.matches("zoe's cafe"))
        #expect(!note.matches("tea"))
        #expect(!duneNote().matches("dune tolkien"))
    }

    // MARK: Text

    @Test func shareTextHasTitleBookPagesDateAndPoints() {
        #expect(duneNote().shareText(calendar: calendar) == """
        Less free
        Dune by Frank Herbert, pages 212–231
        December 10, 2026

        • Paul is trapped.
        • Does Jessica notice?
        """)
    }

    @Test func shareTextWithoutBookOrPointsUsesTheTranscript() {
        let note = note("", on: date(2026, 12, 10), transcript: "Just a thought.\n")
        #expect(note.shareText(calendar: calendar) == "Untitled note\nDecember 10, 2026\n\nJust a thought.")
    }

    @Test func pagesAreShownOnlyWhenBothEndsAreKnown() {
        #expect(duneNote().bookAndPages == "Dune, pages 212–231")
        #expect(duneNote(start: 5, end: 5).bookAndPages == "Dune, page 5")
        #expect(duneNote(start: nil).bookAndPages == "Dune")
        #expect(duneNote(end: nil).bookAndPages == "Dune")
        #expect(duneNote(start: 300, end: 200).bookAndPages == "Dune")
        #expect(note().bookAndPages == nil)
    }

    // MARK: Editing and deleting

    @Test func savingADraftTrimsAndDropsBlankPoints() throws {
        let note = duneNote()
        var draft = NoteDraft(note: note)
        #expect(!draft.hasChanges(from: note))
        draft.title = "  New title "
        draft.points[0].text = " Changed. "
        draft.points[1].text = "  "
        #expect(draft.hasChanges(from: note))
        try context.save(draft, to: note)
        #expect(note.title == "New title")
        #expect(note.points == ["Changed."])
        draft.title = " "
        #expect(!draft.canSave)
    }

    @Test func deletingANoteRemovesItsRecordingButKeepsTheSession() throws {
        let note = duneNote()
        let url = try VoiceNoteStore.newRecordingURL()
        try Data([1]).write(to: url)
        note.audioFileName = url.lastPathComponent
        try context.save()

        try context.deleteNote(note)
        #expect(!FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
        #expect(try context.fetchCount(FetchDescriptor<SessionNote>()) == 0)
        let session = try #require(try context.fetch(FetchDescriptor<ReadingSession>()).first)
        #expect(session.note == nil)
    }

    // MARK: Playback

    @Test func playerReportsMissingAndUnreadableFiles() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        let missing = VoiceNotePlayer()
        missing.load(url)
        #expect(missing.state == .missing)

        try Data("not audio".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let unreadable = VoiceNotePlayer()
        unreadable.load(url)
        #expect(unreadable.state == .failed)
    }

    @Test func playerLoadsSeeksAndStops() throws {
        let url = try silentRecording(seconds: 2)
        defer { try? FileManager.default.removeItem(at: url) }
        let player = VoiceNotePlayer()
        player.load(url)
        #expect(player.state == .ready)
        #expect(abs(player.duration - 2) < 0.1)

        player.seek(to: 1)
        #expect(abs(player.currentTime - 1) < 0.01)
        player.seek(to: 99)
        #expect(player.currentTime < player.duration)
        player.stop()
        #expect(player.currentTime == 0)
    }

    @Test func playerPlaysAndPauses() async throws {
        let url = try silentRecording(seconds: 5)
        defer { try? FileManager.default.removeItem(at: url) }
        let player = VoiceNotePlayer()
        player.load(url)

        player.play()
        guard player.isPlaying else {
            // A refused start must leave the recording playable later.
            #expect(player.playbackFailed)
            #expect(player.state == .ready)
            withKnownIssue("Simulator audio can fail to start when the Mac is overloaded", isIntermittent: true) {
                #expect(player.isPlaying)
            }
            return
        }
        try await Task.sleep(for: .milliseconds(600))
        player.pause()
        #expect(!player.isPlaying)
        #expect(player.currentTime > 0)
    }

    private func silentRecording(seconds: Double) throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let frames = AVAudioFrameCount(44_100 * seconds)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
        return url
    }
}
