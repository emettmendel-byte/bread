import AVFAudio
import Foundation
import Speech

nonisolated enum TranscriptionError: Error, Equatable {
    /// iOS has no on-device speech model for the reader's language.
    case unsupportedLanguage
    case unreadableAudio
}

/// Turns speech into text on the device.
nonisolated protocol SpeechTranscribing: Sendable {
    /// Transcription that follows the microphone. Nil when the language model
    /// isn't installed yet; transcribe the file afterwards instead.
    func startLive() async throws -> (any LiveTranscribing)?
    /// Transcribes a finished recording, downloading Apple's language model first if needed.
    /// `onDownload` gets the fraction downloaded, 0...1.
    func transcribe(_ url: URL, onDownload: @escaping @Sendable (Double) -> Void) async throws -> String
}

nonisolated protocol LiveTranscribing: Sendable {
    /// The whole transcript so far, each time it changes.
    var updates: AsyncStream<String> { get }
    /// Called on an audio thread.
    func append(_ buffer: AVAudioPCMBuffer)
    /// Ends the audio and returns the final transcript.
    func finish() async throws -> String
    func cancel() async
}

/// Apple's `SpeechAnalyzer`. It only ever runs on the device: audio is never sent to a server,
/// so it doesn't need the speech recognition permission that `SFSpeechRecognizer` does.
nonisolated struct AppleSpeechTranscriber: SpeechTranscribing {
    var locale: Locale = .current

    func startLive() async throws -> (any LiveTranscribing)? {
        let engine = try await Engine.make(for: locale)
        guard await AssetInventory.status(forModules: [engine.module]) == .installed,
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [engine.module])
        else { return nil }
        return try await LiveSession(engine: engine, format: format)
    }

    func transcribe(
        _ url: URL, onDownload: @escaping @Sendable (Double) -> Void
    ) async throws -> String {
        let engine = try await Engine.make(for: locale)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [engine.module]) {
            onDownload(0)
            let observation = request.progress.observe(\.fractionCompleted) { progress, _ in
                onDownload(progress.fractionCompleted)
            }
            defer { observation.invalidate() }
            try await request.downloadAndInstall()
            onDownload(1)
        }
        try Task.checkCancellation()

        let file = try AVAudioFile(forReading: url)
        guard file.length > 0 else { throw TranscriptionError.unreadableAudio }
        let analyzer = SpeechAnalyzer(modules: [engine.module])
        return try await withTaskCancellationHandler {
            async let transcript = engine.transcript(onUpdate: { _ in })
            if let end = try await analyzer.analyzeSequence(from: file) {
                try await analyzer.finalizeAndFinish(through: end)
            } else {
                await analyzer.cancelAndFinishNow()
            }
            return try await transcript
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    /// `SpeechTranscriber` where the device supports it, otherwise the on-device dictation model.
    enum Engine: Sendable {
        case speech(SpeechTranscriber)
        case dictation(DictationTranscriber)

        static func make(for locale: Locale) async throws -> Engine {
            if SpeechTranscriber.isAvailable,
               let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
                return .speech(SpeechTranscriber(
                    locale: supported,
                    transcriptionOptions: [],
                    reportingOptions: [.volatileResults, .fastResults],
                    attributeOptions: []
                ))
            }
            if let supported = await DictationTranscriber.supportedLocale(equivalentTo: locale) {
                return .dictation(DictationTranscriber(
                    locale: supported,
                    contentHints: [],
                    transcriptionOptions: [.punctuation],
                    reportingOptions: [.volatileResults],
                    attributeOptions: []
                ))
            }
            throw TranscriptionError.unsupportedLanguage
        }

        var module: any SpeechModule {
            switch self {
            case .speech(let transcriber): transcriber
            case .dictation(let transcriber): transcriber
            }
        }

        /// Collects results until the analyzer finishes.
        func transcript(onUpdate: (String) -> Void) async throws -> String {
            var text = TranscriptBuilder()
            switch self {
            case .speech(let transcriber):
                for try await result in transcriber.results {
                    text.add(String(result.text.characters), isFinal: result.isFinal)
                    onUpdate(text.current)
                }
            case .dictation(let transcriber):
                for try await result in transcriber.results {
                    text.add(String(result.text.characters), isFinal: result.isFinal)
                    onUpdate(text.current)
                }
            }
            return text.current
        }
    }
}

/// Joins finished phrases with the guess still being revised.
nonisolated struct TranscriptBuilder {
    private var finished = ""
    private var pending = ""

    mutating func add(_ text: String, isFinal: Bool) {
        if isFinal {
            finished = Self.join(finished, text)
            pending = ""
        } else {
            pending = text
        }
    }

    var current: String {
        Self.join(finished, pending).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func join(_ first: String, _ second: String) -> String {
        // Phrases usually carry their own leading space, but not always.
        guard let last = first.last, let next = second.first,
              !last.isWhitespace, !next.isWhitespace, ".?!,;:".contains(last)
        else { return first + second }
        return first + " " + second
    }
}

/// One microphone recording being transcribed as it happens.
nonisolated private final class LiveSession: LiveTranscribing, @unchecked Sendable {
    let updates: AsyncStream<String>
    private let analyzer: SpeechAnalyzer
    private let input: AsyncStream<AnalyzerInput>.Continuation
    private let results: Task<String, any Error>
    private let format: AVAudioFormat
    /// Only touched from the audio thread.
    private var converter: AVAudioConverter?

    init(engine: AppleSpeechTranscriber.Engine, format: AVAudioFormat) async throws {
        self.format = format
        let (inputs, input) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let (updates, updated) = AsyncStream.makeStream(of: String.self, bufferingPolicy: .bufferingNewest(1))
        self.input = input
        self.updates = updates
        analyzer = SpeechAnalyzer(modules: [engine.module])
        results = Task {
            defer { updated.finish() }
            return try await engine.transcript { updated.yield($0) }
        }
        do {
            try await analyzer.prepareToAnalyze(in: format)
            try await analyzer.start(inputSequence: inputs)
        } catch {
            await cancel()
            throw error
        }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            // Without this, the first samples are padded and timestamps drift.
            converter?.primeMethod = .none
        }
        guard let converter else { return }
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
        // The converter calls its block before `convert` returns, on this same thread.
        nonisolated(unsafe) var source: AVAudioPCMBuffer? = buffer
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, state in
            defer { source = nil }
            state.pointee = source == nil ? .noDataNow : .haveData
            return source
        }
        guard status != .error, output.frameLength > 0 else { return }
        input.yield(AnalyzerInput(buffer: output))
    }

    func finish() async throws -> String {
        input.finish()
        return try await withTaskCancellationHandler {
            try await analyzer.finalizeAndFinishThroughEndOfInput()
            return try await results.value
        } onCancel: {
            Task { await cancel() }
        }
    }

    func cancel() async {
        input.finish()
        results.cancel()
        await analyzer.cancelAndFinishNow()
    }
}
