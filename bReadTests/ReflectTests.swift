import AVFAudio
import Foundation
import SwiftData
import Testing
@testable import bRead

// MARK: Fakes

private struct FakeSummarizer: NoteSummarizing {
    var availability = SummarizerAvailability.available
    var result: NoteSummary? = NoteSummary(title: "Less free, not more", points: ["You felt for the other side."])

    /// Returned when asked again with `strict`; nil returns `result` again.
    var strictResult: NoteSummary?

    func summarize(_ transcript: String, maxPoints: Int, strict: Bool) async throws -> NoteSummary {
        guard let result else { throw CancellationError() }
        return strict ? strictResult ?? result : result
    }
}

/// Writes a real (empty) file, so tests can check that it gets deleted.
private final class FakeRecorder: VoiceRecording {
    var isAllowed = true
    var isRecording = false
    private(set) var urls: [URL] = []
    private(set) var events: AsyncStream<RecordingEvent>.Continuation?

    func requestPermission() async -> Bool { isAllowed }

    func start(
        to url: URL, onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    ) throws -> AsyncStream<RecordingEvent> {
        try Data().write(to: url)
        urls.append(url)
        isRecording = true
        let (stream, continuation) = AsyncStream.makeStream(of: RecordingEvent.self)
        events = continuation
        return stream
    }

    func stop() -> Double {
        guard isRecording else { return 0 }
        isRecording = false
        events?.finish()
        return 18
    }
}

private struct FakeTranscriber: SpeechTranscribing {
    var text: String? = "I didn't expect to feel bad for the Harkonnen side at all."
    var live: FakeLive?

    func startLive() async throws -> (any LiveTranscribing)? { live }

    func transcribe(_ url: URL, onDownload: @escaping @Sendable (Double) -> Void) async throws -> String {
        guard let text else { throw TranscriptionError.unreadableAudio }
        return text
    }
}

private struct FakeLive: LiveTranscribing {
    var text: String?
    let updates = AsyncStream<String> { $0.finish() }
    func append(_ buffer: AVAudioPCMBuffer) {}
    func finish() async throws -> String {
        guard let text else { throw TranscriptionError.unreadableAudio }
        return text
    }
    func cancel() async {}
}

// MARK: Writing the note

struct NoteWriterTests {
    private let transcript = "I didn't expect to feel bad for the Harkonnen side. Paul seeing 2 futures makes him less free."

    @Test(arguments: [
        ("", "Voice note"),
        ("  \n ", "Voice note"),
        ("Loved it.", "Loved it"),
        ("one two three four five six seven eight", "one two three four five six seven eight"),
        ("I didn't expect to feel bad for him, honestly", "I didn't expect to feel bad for him…"),
    ])
    func fallbackTitle(transcript: String, title: String) {
        #expect(NoteWriter.fallbackTitle(for: transcript) == title)
    }

    @Test func usesTheSummary() async {
        let outcome = await NoteWriter.write(from: transcript, using: FakeSummarizer())
        #expect(outcome == .written(NoteSummary(
            title: "Less free, not more", points: ["You felt for the other side."]
        )))
    }

    @Test(arguments: [SummarizerAvailability.deviceNotEligible, .turnedOff, .modelDownloading])
    func unavailableModelFallsBackToFirstWords(availability: SummarizerAvailability) async {
        let outcome = await NoteWriter.write(from: transcript, using: FakeSummarizer(availability: availability))
        #expect(outcome == .unavailable(
            NoteSummary(title: "I didn't expect to feel bad for the…", points: []), availability
        ))
    }

    @Test func failedModelFallsBackToFirstWords() async {
        let outcome = await NoteWriter.write(from: transcript, using: FakeSummarizer(result: nil))
        #expect(outcome == .failed(NoteSummary(title: "I didn't expect to feel bad for the…", points: [])))
    }

    @Test func aFewWordsAreKeptAsTheyAre() async {
        let outcome = await NoteWriter.write(from: "Really good.", using: FakeSummarizer())
        #expect(outcome == .tooShort(NoteSummary(title: "Really good", points: [])))
    }

    @Test func shortTranscriptsGetFewPoints() async {
        let summary = NoteSummary(title: "t", points: ["You a.", "You b.", "You c."])
        let outcome = await NoteWriter.write(from: transcript, using: FakeSummarizer(result: summary))
        #expect(outcome.summary.points == ["You a.", "You b."])
    }

    @Test func dropsPointsWithNamesOrNumbersTheReaderNeverSaid() async {
        let summary = NoteSummary(
            title: "Sympathy for Baron Vladimir", points: ["You pitied Frank Herbert's villain.", "You pitied the Harkonnens."]
        )
        let outcome = await NoteWriter.write(from: transcript, using: FakeSummarizer(result: summary))
        #expect(outcome == .written(NoteSummary(
            title: "I didn't expect to feel bad for the…", points: ["You pitied the Harkonnens."]
        )))
    }

    private let spoken = "So, this section was actually super interesting because basically it talked about how the brain can actually be decomposed into, um, like physical structures and how we can use heuristics to break down the consciousness problem."

    /// What the older on-device model returned on a real iPhone: the transcript as the title, and twice as a point.
    private var copied: NoteSummary {
        NoteSummary(title: String(spoken.dropFirst(4)), points: [spoken, String(spoken.dropFirst(4))])
    }

    @Test func asksAgainWhenTheModelCopiesTheTranscript() async {
        let better = NoteSummary(title: "The brain as physical structures", points: ["Heuristics can break down the consciousness problem."])
        let outcome = await NoteWriter.write(from: spoken, using: FakeSummarizer(result: copied, strictResult: better))
        #expect(outcome == .written(better))
    }

    @Test func aCopiedNoteIsCleanedUpWhenAskingAgainDoesNotHelp() async {
        let outcome = await NoteWriter.write(from: spoken, using: FakeSummarizer(result: copied))
        #expect(outcome.summary.title == NoteWriter.fallbackTitle(for: spoken))
        #expect(outcome.summary.points == [
            "This section was actually super interesting because basically it talked about how the brain can actually be decomposed into like physical structures and how we can use heuristics to break down the consciousness problem.",
        ])
    }

    @Test func aGoodNoteIsNotAskedForAgain() {
        let note = NoteSummary(title: "The brain as physical structures", points: ["You found this section super interesting.", "Heuristics can break down the consciousness problem."])
        #expect(!NoteWriter.isCopied(note, from: spoken))
    }

    @Test(arguments: [
        ("So, um, you liked it", "You liked it"),
        ("Okay so the ending, uh, was tense.", "The ending was tense."),
        ("Um I think it drags", "I think it drags"),
        ("You think, um , it drags", "You think it drags"),
        ("You liked the album \"Uh Huh Her\"", "You liked the album \"Uh Huh Her\""),
    ])
    func tidiesSpokenFiller(text: String, tidied: String) {
        #expect(NoteWriter.tidied(text) == tidied)
    }

    @Test(arguments: [
        ("You think Paul's futures make him less free", true),
        ("You liked it. You'd reread it", true),
        ("You saw 2 futures", true),
        ("You saw 14 futures", false),
        ("You felt bad for Arrakis", false),
    ])
    func grounding(text: String, isGrounded: Bool) {
        #expect(NoteWriter.isGrounded(text, in: transcript) == isGrounded)
    }

    @Test func transcriptBuilderReplacesGuessesWithFinalText() {
        var builder = TranscriptBuilder()
        builder.add("I did", isFinal: false)
        builder.add("I didn't expect it.", isFinal: true)
        builder.add("Paul", isFinal: false)
        #expect(builder.current == "I didn't expect it. Paul")
        builder.add(" Paul is less free.", isFinal: true)
        #expect(builder.current == "I didn't expect it. Paul is less free.")
    }

    @Test func levelIsZeroForSilenceAndOneForFullScale() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 100))
        buffer.frameLength = 100
        let samples = try #require(buffer.floatChannelData?[0])
        for index in 0..<100 { samples[index] = 0 }
        #expect(RecordingWriter.level(of: buffer) == 0)
        for index in 0..<100 { samples[index] = 1 }
        #expect(RecordingWriter.level(of: buffer) == 1)
    }
}

struct RecordingWriterTests {
    @Test func writesAPlayableFileAndReportsItsLength() throws {
        let url = try VoiceNoteStore.newRecordingURL()
        defer { VoiceNoteStore.delete(url.lastPathComponent) }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let (_, events) = AsyncStream.makeStream(of: RecordingEvent.self)
        let writer = try RecordingWriter(url: url, format: format, events: events, onBuffer: nil)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800))
        buffer.frameLength = 4_800
        for _ in 0..<10 { writer.write(buffer) }
        #expect(writer.close() == 1)
        writer.write(buffer) // Arrives after closing: ignored.
        #expect(writer.close() == 1)
        let file = try AVAudioFile(forReading: url)
        #expect(abs(Double(file.length) / 48_000 - 1) < 0.1)
    }
}

// MARK: The flow

@MainActor
struct ReflectModelTests {
    private let recorder = FakeRecorder()

    private func makeModel(
        transcriber: FakeTranscriber = FakeTranscriber(), summarizer: FakeSummarizer = FakeSummarizer()
    ) -> ReflectModel {
        ReflectModel(recorder: recorder, transcriber: transcriber, summarizer: summarizer)
    }

    private func makeSession() throws -> (ModelContext, ReadingSession) {
        let context = ModelContext(try ModelContainer(
            for: Book.self, ReadingSession.self, SessionNote.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ))
        let session = ReadingSession()
        context.insert(session)
        session.end()
        return (context, session)
    }

    private func wait(for phase: ReflectModel.Phase, in model: ReflectModel) async throws {
        for _ in 0..<500 where model.phase != phase { try await Task.sleep(for: .milliseconds(10)) }
        try #require(model.phase == phase)
    }

    private func record(_ model: ReflectModel) async throws {
        model.startRecording()
        try await wait(for: .recording, in: model)
        model.stopRecording()
        try await wait(for: .review, in: model)
    }

    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    @Test func savesOneNoteWithTheReadersEdits() async throws {
        let (context, session) = try makeSession()
        let model = makeModel()
        try await record(model)
        #expect(model.title == "Less free, not more")
        model.title = "My title"
        _ = model.addPoint()
        try model.save(for: session, in: context)
        model.discard()

        let note = try #require(try context.fetch(FetchDescriptor<SessionNote>()).first)
        #expect(try context.fetchCount(FetchDescriptor<SessionNote>()) == 1)
        #expect(note.session === session)
        #expect(note.title == "My title")
        #expect(note.points == ["You felt for the other side."])
        #expect(note.transcript == "I didn't expect to feel bad for the Harkonnen side at all.")
        #expect(note.audioSeconds == 18)
        let url = try #require(note.audioURL)
        #expect(exists(url))
        VoiceNoteStore.delete(url.lastPathComponent)
    }

    @Test func skipDeletesTheRecordingAndSavesNothing() async throws {
        let model = makeModel()
        try await record(model)
        #expect(model.hasSomethingToLose)
        #expect(exists(recorder.urls[0]))
        model.discard()
        #expect(!exists(recorder.urls[0]))
        #expect(!model.canSave)
    }

    @Test func skipWhileRecordingStopsAndDeletes() async throws {
        let model = makeModel()
        model.startRecording()
        try await wait(for: .recording, in: model)
        model.discard()
        #expect(!recorder.isRecording)
        #expect(!exists(recorder.urls[0]))
    }

    @Test func startingOverDeletesOnlyTheOldRecording() async throws {
        let model = makeModel()
        try await record(model)
        model.startOver()
        #expect(model.title.isEmpty && model.points.isEmpty && model.transcript.isEmpty)
        try await record(model)
        #expect(recorder.urls.count == 2)
        #expect(!exists(recorder.urls[0]))
        #expect(exists(recorder.urls[1]))
        model.discard()
    }

    @Test func failedTranscriptionKeepsTheRecording() async throws {
        let (context, session) = try makeSession()
        let model = makeModel(transcriber: FakeTranscriber(text: nil))
        try await record(model)
        #expect(model.transcriptProblem == .failed)
        #expect(exists(recorder.urls[0]))
        try model.save(for: session, in: context)
        #expect(session.note?.title == "Voice note")
        #expect(session.note?.audioURL == recorder.urls[0])
        VoiceNoteStore.delete(recorder.urls[0].lastPathComponent)
    }

    @Test(arguments: [("From the microphone.", "From the microphone."), (nil, "From the file.")])
    func usesLiveTextAndFallsBackToTheFile(live: String?, expected: String) async throws {
        let model = makeModel(transcriber: FakeTranscriber(text: "From the file.", live: FakeLive(text: live)))
        try await record(model)
        #expect(model.transcript == expected)
        model.discard()
    }

    @Test func interruptionAndLimitKeepWhatWasRecorded() async throws {
        let model = makeModel()
        model.startRecording()
        try await wait(for: .recording, in: model)
        recorder.events?.yield(.interrupted)
        try await wait(for: .review, in: model)
        #expect(model.wasInterrupted)
        #expect(exists(recorder.urls[0]))

        model.startOver()
        #expect(!model.wasInterrupted)
        model.startRecording()
        try await wait(for: .recording, in: model)
        recorder.events?.yield(.progress(seconds: ReflectModel.maxSeconds, level: 0.5))
        try await wait(for: .review, in: model)
        #expect(model.reachedLimit)
        model.discard()
    }

    @Test func deniedMicrophoneStillAllowsTyping() async throws {
        let (context, session) = try makeSession()
        recorder.isAllowed = false
        let model = makeModel()
        model.startRecording()
        try await wait(for: .microphoneDenied, in: model)
        model.typeInstead()
        #expect(model.phase == .typing)
        #expect(!model.canSave && !model.canWriteNote)
        model.transcript = "I want to reread the ending"
        model.writeItMyself()
        #expect(model.canSave && model.canRewriteNote)
        try model.save(for: session, in: context)
        #expect(session.note?.title == "I want to reread the ending")
        #expect(session.note?.audioFileName == nil)
    }

    @Test func typedThoughtsAreWrittenIntoANote() async throws {
        let (context, session) = try makeSession()
        let model = makeModel()
        model.typeInstead()
        #expect(model.phase == .typing)
        model.transcript = "I didn't expect to feel bad for the Harkonnen side at all, honestly."
        model.writeNote()
        try await wait(for: .review, in: model)
        #expect(model.title == "Less free, not more")
        #expect(model.points.map(\.text) == ["You felt for the other side."])
        try model.save(for: session, in: context)
        #expect(session.note?.transcript == "I didn't expect to feel bad for the Harkonnen side at all, honestly.")
        #expect(session.note?.audioFileName == nil)
        #expect(recorder.urls.isEmpty)
    }

    @Test func redoingANoteRewritesItAndKeepsItsRecordingAndDate() async throws {
        let (context, session) = try makeSession()
        let first = makeModel()
        try await record(first)
        try first.save(for: session, in: context)
        let note = try #require(session.note)
        note.title = "Typed by hand"
        note.points = []
        let date = Date(timeIntervalSince1970: 1_000_000)
        note.createdAt = date
        let audio = try #require(note.audioURL)

        let redo = ReflectModel(
            editing: note, recorder: recorder, transcriber: FakeTranscriber(), summarizer: FakeSummarizer()
        )
        #expect(redo.isRedo && redo.phase == .review && redo.hasAudio)
        #expect(!redo.hasSomethingToLose)
        #expect(redo.canRewriteNote)
        redo.rewriteNote()
        for _ in 0..<500 where redo.title != "Less free, not more" { try await Task.sleep(for: .milliseconds(10)) }
        #expect(redo.title == "Less free, not more")
        #expect(redo.hasSomethingToLose)
        try redo.save(for: session, in: context)

        #expect(try context.fetchCount(FetchDescriptor<SessionNote>()) == 1)
        #expect(note.title == "Less free, not more")
        #expect(note.points == ["You felt for the other side."])
        #expect(note.createdAt == date)
        #expect(note.audioURL == audio)
        #expect(note.audioSeconds == 18)
        #expect(exists(audio))
        VoiceNoteStore.delete(audio.lastPathComponent)
    }

    @Test func cancellingARedoLeavesTheNoteAndRecording() async throws {
        let (context, session) = try makeSession()
        let first = makeModel()
        try await record(first)
        try first.save(for: session, in: context)
        let note = try #require(session.note)
        let audio = try #require(note.audioURL)

        let redo = ReflectModel(
            editing: note, recorder: recorder, transcriber: FakeTranscriber(), summarizer: FakeSummarizer()
        )
        redo.startOver()
        redo.startRecording()
        try await wait(for: .recording, in: redo)
        redo.stopRecording()
        try await wait(for: .review, in: redo)
        redo.discard()
        #expect(exists(audio))
        #expect(!exists(recorder.urls[1]))
        #expect(note.audioURL == audio)
        VoiceNoteStore.delete(audio.lastPathComponent)
    }

    @Test func sessionsWithoutANoteCanBeReflectedOnLater() throws {
        let (context, session) = try makeSession()
        let now = Date.now
        let book = Book(openLibraryKey: "/works/OL1W", title: "Dune", authors: [])
        context.insert(book)
        session.book = book
        session.accumulatedSeconds = 600
        session.endedAt = now.addingTimeInterval(-3 * 24 * 60 * 60)
        #expect(session.canReflectLater(now: now))

        session.endedAt = now.addingTimeInterval(-15 * 24 * 60 * 60)
        #expect(!session.canReflectLater(now: now))

        session.endedAt = now
        session.accumulatedSeconds = 30
        #expect(!session.canReflectLater(now: now))

        session.accumulatedSeconds = 600
        let note = SessionNote(title: "t", points: [], transcript: "")
        context.insert(note)
        session.note = note
        #expect(!session.canReflectLater(now: now))
    }

    @Test func reflectingAgainReplacesTheNoteAndItsRecording() async throws {
        let (context, session) = try makeSession()
        for _ in 0..<2 {
            let model = makeModel()
            try await record(model)
            try model.save(for: session, in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<SessionNote>()) == 1)
        #expect(!exists(recorder.urls[0]))
        #expect(exists(recorder.urls[1]))
        VoiceNoteStore.delete(recorder.urls[1].lastPathComponent)
    }

    @Test func summaryLineLeavesOutMissingPages() {
        let start = Date(timeIntervalSince1970: 0)
        let book = Book(openLibraryKey: "/works/1", title: "Dune", authors: [])
        let session = ReadingSession(book: book, startedAt: start, startPage: 212)
        session.end(at: start.addingTimeInterval(24 * 60 + 5))
        #expect(session.reflectSummary == "24 minutes of Dune")
        session.endPage = 231
        #expect(session.reflectSummary == "24 minutes of Dune, pages 212–231")
    }
}
