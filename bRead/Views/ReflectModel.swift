import AVFAudio
import Foundation
import Observation
import SwiftData

/// Runs one reflection: record, transcribe, summarize, then hold the draft while the reader edits it.
/// The recording stays on disk until the note is saved or the reader discards it.
@Observable
final class ReflectModel {
    enum Phase: Equatable {
        case ready
        case starting
        case recording
        /// Typing or dictating the reader's thoughts, before a note is written from them.
        case typing
        /// `download` is the fraction of Apple's speech model downloaded, if that's under way.
        case transcribing(download: Double?)
        case summarizing
        case review
        case microphoneDenied
        case recordingFailed
    }

    /// Why the transcript is missing or incomplete.
    enum TranscriptProblem: Equatable {
        case failed, unsupportedLanguage, nothingHeard
    }

    struct Point: Identifiable, Equatable {
        let id = UUID()
        var text: String
    }

    struct Recording: Equatable {
        let url: URL
        var seconds: Double
    }

    static let targetSeconds = 30.0
    static let maxSeconds = 120.0

    private(set) var phase = Phase.ready
    private(set) var recording: Recording?
    private(set) var meter = LevelMeter()
    private(set) var wasInterrupted = false
    private(set) var reachedLimit = false
    private(set) var transcriptProblem: TranscriptProblem?
    private(set) var outcome: NoteWriter.Outcome?

    var title = ""
    var points: [Point] = []
    var transcript = ""

    /// The note being redone, if this reflection edits one that was already saved.
    let editedNote: SessionNote?
    /// The saved note's recording, kept unless the reader records again.
    private(set) var keptAudio: (fileName: String, seconds: Double?)?
    /// The note as it was saved, to tell whether redoing it changed anything.
    private let original: (title: String, points: [String], transcript: String)?

    /// The transcript the current title and points came from.
    private var summarizedTranscript = ""
    private var live: (any LiveTranscribing)?
    /// The start, recording or processing under way. Cancelled by starting over, skipping or typing.
    private var work: Task<Void, Never>?
    private var updates: Task<Void, Never>?
    private var isFinished = false

    private let recorder: any VoiceRecording
    private let transcriber: any SpeechTranscribing
    private let summarizer: any NoteSummarizing

    init(
        recorder: any VoiceRecording = VoiceRecorder(),
        transcriber: any SpeechTranscribing = AppleSpeechTranscriber(),
        summarizer: any NoteSummarizing = AppleNoteSummarizer()
    ) {
        self.recorder = recorder
        self.transcriber = transcriber
        self.summarizer = summarizer
        editedNote = nil
        original = nil
    }

    /// Redoes a saved note: starts at review with its words, ready to write the note again or record again.
    init(
        editing note: SessionNote,
        recorder: any VoiceRecording = VoiceRecorder(),
        transcriber: any SpeechTranscribing = AppleSpeechTranscriber(),
        summarizer: any NoteSummarizing = AppleNoteSummarizer()
    ) {
        self.recorder = recorder
        self.transcriber = transcriber
        self.summarizer = summarizer
        editedNote = note
        original = (note.title, note.points, note.transcript)
        title = note.title
        points = note.points.map { Point(text: $0) }
        transcript = note.transcript
        keptAudio = note.audioFileName.map { ($0, note.audioSeconds) }
        phase = .review
    }

    var isRedo: Bool { editedNote != nil }

    /// True when the note has a recording: a new one, or the one kept from the note being redone.
    var hasAudio: Bool { recording != nil || keptAudio != nil }
    var audioSeconds: Double? { recording?.seconds ?? keptAudio?.seconds }

    // MARK: What the view needs to know

    /// True when leaving would lose something, so the reader must confirm first.
    var hasSomethingToLose: Bool {
        if let original {
            return recording != nil || keptAudio == nil && editedNote?.audioFileName != nil
                || title != original.title || transcript != original.transcript
                || points.map(\.text) != original.points
        }
        return recording != nil || hasText
    }

    var canSave: Bool { phase == .review && (hasAudio || hasText) }

    /// True while typing, once there is something to write a note from.
    var canWriteNote: Bool { phase == .typing && !transcript.trimmed.isEmpty }

    private var hasText: Bool {
        ([title, transcript] + points.map(\.text)).contains { !$0.trimmed.isEmpty }
    }

    /// True when the transcript was typed or corrected since the note was written from it.
    var canRewriteNote: Bool {
        !transcript.trimmed.isEmpty
            && transcript.trimmed != summarizedTranscript
            && summarizer.availability == .available
    }

    // MARK: Recording

    func startRecording() {
        guard phase == .ready || phase == .microphoneDenied || phase == .recordingFailed else { return }
        phase = .starting
        work = Task { await record() }
    }

    private func record() async {
        guard await recorder.requestPermission() else {
            if !Task.isCancelled { phase = .microphoneDenied }
            return
        }
        // Live text is a bonus: if it can't start, the finished file is transcribed instead.
        let live = try? await transcriber.startLive()
        guard !Task.isCancelled else {
            await live?.cancel()
            return
        }
        let events: AsyncStream<RecordingEvent>
        do {
            let url = try VoiceNoteStore.newRecordingURL()
            recording = Recording(url: url, seconds: 0)
            var onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
            if let live { onBuffer = { live.append($0) } }
            events = try recorder.start(to: url, onBuffer: onBuffer)
        } catch {
            deleteRecording()
            phase = .recordingFailed
            await live?.cancel()
            return
        }
        self.live = live
        phase = .recording
        if let live {
            updates = Task { [weak self] in
                for await text in live.updates {
                    guard !Task.isCancelled, let self, self.phase == .recording else { return }
                    self.transcript = text
                }
            }
        }
        for await event in events {
            guard !Task.isCancelled, phase == .recording else { return }
            switch event {
            case .progress(let seconds, let level):
                meter.add(level: level, seconds: seconds)
                if seconds >= Self.maxSeconds {
                    reachedLimit = true
                    stopRecording()
                }
            case .interrupted:
                wasInterrupted = true
                stopRecording()
            }
        }
    }

    /// Stops and turns the recording into a draft note.
    func stopRecording() {
        guard phase == .recording else { return }
        recording?.seconds = recorder.stop()
        updates?.cancel()
        process(finishing: live)
        live = nil
    }

    /// iOS suspends the app soon after it leaves the screen, so close the file while we can.
    func appMovedToBackground() {
        guard phase == .recording else { return }
        wasInterrupted = true
        stopRecording()
    }

    func retryTranscription() {
        guard phase == .review, recording != nil else { return }
        process(finishing: nil)
    }

    // MARK: Transcript and note

    private func process(finishing live: (any LiveTranscribing)?) {
        phase = .transcribing(download: nil)
        transcriptProblem = nil
        work = Task {
            await transcribe(finishing: live)
            guard !Task.isCancelled else { return }
            await summarize()
        }
    }

    private func transcribe(finishing live: (any LiveTranscribing)?) async {
        guard let recording else { return }
        if let live, let text = try? await live.finish(), !text.trimmed.isEmpty {
            if !Task.isCancelled { transcript = text.trimmed }
            return
        }
        guard !Task.isCancelled else { return }
        do {
            let text = try await transcriber.transcribe(recording.url) { [weak self] fraction in
                Task { @MainActor in self?.downloadProgressed(to: fraction) }
            }
            guard !Task.isCancelled else { return }
            if text.trimmed.isEmpty {
                // Keep any live text: it's better than nothing.
                if transcript.trimmed.isEmpty { transcriptProblem = .nothingHeard }
            } else {
                transcript = text.trimmed
            }
        } catch {
            guard !Task.isCancelled else { return }
            transcriptProblem = error as? TranscriptionError == .unsupportedLanguage
                ? .unsupportedLanguage : .failed
        }
    }

    private func downloadProgressed(to fraction: Double) {
        guard case .transcribing = phase else { return }
        phase = .transcribing(download: fraction < 1 ? fraction : nil)
    }

    private func summarize() async {
        let source = transcript.trimmed
        guard !source.isEmpty else {
            phase = .review
            return
        }
        phase = .summarizing
        let outcome = await NoteWriter.write(from: source, using: summarizer)
        guard !Task.isCancelled else { return }
        self.outcome = outcome
        title = outcome.summary.title
        points = outcome.summary.points.map { Point(text: $0) }
        summarizedTranscript = source
        phase = .review
    }

    /// Writes the title and points again from the transcript as it reads now.
    func rewriteNote() {
        guard phase == .review, canRewriteNote else { return }
        work = Task { await summarize() }
    }

    /// Goes straight to the editable note: instead of recording, or instead of waiting.
    ///
    /// Before anything is recorded, this opens the typing step, where the note is written from
    /// what the reader types just as it would be from what they say. While a recording is being
    /// processed, it goes straight to the note so the reader can write it themselves.
    func typeInstead() {
        work?.cancel()
        work = nil
        phase = recording == nil && !isRedo ? .typing : .review
    }

    /// Writes the title and points from what the reader typed.
    func writeNote() {
        guard canWriteNote else { return }
        work = Task { await summarize() }
    }

    /// Skips the note writing and goes to the blank note, keeping what was typed.
    func writeItMyself() {
        guard phase == .typing else { return }
        phase = .review
    }

    func addPoint() -> Point.ID {
        let point = Point(text: "")
        points.append(point)
        return point.id
    }

    // MARK: Finishing

    /// Deletes the recording and the draft, ready to record again.
    func startOver() {
        work?.cancel()
        work = nil
        updates?.cancel()
        updates = nil
        recorder.stop()
        if let live { Task { await live.cancel() } }
        live = nil
        deleteRecording()
        keptAudio = nil
        title = ""
        points = []
        transcript = ""
        summarizedTranscript = ""
        outcome = nil
        transcriptProblem = nil
        wasInterrupted = false
        reachedLimit = false
        meter = LevelMeter()
        phase = .ready
    }

    /// Skip: saves nothing and deletes the recording. Does nothing once the note is saved.
    func discard() {
        guard !isFinished else { return }
        isFinished = true
        startOver()
    }

    /// Saves one note for `session`. If this throws, nothing is lost and it can be tried again.
    func save(for session: ReadingSession, in context: ModelContext) throws {
        guard canSave, !isFinished else { return }
        let transcript = transcript.trimmed
        let title = title.trimmed
        let audioFileName = recording?.url.lastPathComponent ?? keptAudio?.fileName
        // A session has one note, so reflecting on it again updates that note.
        let existing = session.note
        let replacedAudio = existing?.audioFileName
        let note = existing ?? SessionNote(title: "", points: [], transcript: "")
        // A redone note keeps its date, so it stays with the day it was first written.
        if existing == nil { note.createdAt = .now }
        note.title = title.isEmpty ? NoteWriter.fallbackTitle(for: transcript) : title
        note.points = points.map(\.text.trimmed).filter { !$0.isEmpty }
        note.transcript = transcript
        note.audioFileName = audioFileName
        note.audioSeconds = audioSeconds
        if existing == nil {
            context.insert(note)
            note.session = session
        }
        do {
            try context.save()
        } catch {
            // Don't leave a note behind that points at a recording the reader may yet discard.
            if existing == nil { context.delete(note) }
            throw error
        }
        isFinished = true
        if let replacedAudio, replacedAudio != audioFileName { VoiceNoteStore.delete(replacedAudio) }
    }

    private func deleteRecording() {
        if let recording { VoiceNoteStore.delete(recording.url.lastPathComponent) }
        recording = nil
    }
}

/// The timer and the last few loudness readings. Separate from the model so that only
/// the meter redraws as they change, about ten times a second.
@Observable
final class LevelMeter {
    static let barCount = 24
    private(set) var seconds = 0.0
    private(set) var levels: [Double] = []

    func add(level: Double, seconds: Double) {
        self.seconds = seconds
        levels.append(level)
        if levels.count > Self.barCount { levels.removeFirst() }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
