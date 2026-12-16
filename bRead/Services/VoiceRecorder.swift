import AVFAudio
import UIKit

/// What a recording in progress reports back.
nonisolated enum RecordingEvent: Sendable, Equatable {
    /// Seconds written to the file so far, and the loudness of the latest audio, 0...1.
    case progress(seconds: Double, level: Double)
    /// The system stopped the microphone, for example for a phone call.
    case interrupted
}

/// Records one voice note at a time to a file.
protocol VoiceRecording: AnyObject {
    /// Asks for the microphone if the reader hasn't been asked yet.
    func requestPermission() async -> Bool
    /// Starts recording to `url`. `onBuffer` gets the same audio, on an audio thread.
    func start(
        to url: URL,
        onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    ) throws -> AsyncStream<RecordingEvent>
    /// Stops and closes the file. Returns the seconds recorded. Safe to call when not recording.
    @discardableResult func stop() -> Double
}

enum VoiceRecorderError: Error {
    case noMicrophone
}

final class VoiceRecorder: VoiceRecording {
    private var engine: AVAudioEngine?
    private var writer: RecordingWriter?
    private var events: AsyncStream<RecordingEvent>.Continuation?
    private var observers: [any NSObjectProtocol] = []

    func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start(
        to url: URL,
        onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    ) throws -> AsyncStream<RecordingEvent> {
        stop()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .default, options: .allowBluetoothHFP)
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try session.setActive(true)

            let engine = AVAudioEngine()
            let format = engine.inputNode.outputFormat(forBus: 0)
            // Installing a tap with an empty format crashes.
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw VoiceRecorderError.noMicrophone
            }
            let (stream, continuation) = AsyncStream.makeStream(of: RecordingEvent.self)
            let writer = try RecordingWriter(
                url: url, format: format, events: continuation, onBuffer: onBuffer
            )
            self.engine = engine
            self.writer = writer
            events = continuation

            Self.installTap(on: engine.inputNode, format: format, writer: writer)
            engine.prepare()
            try engine.start()
            observeInterruptions(of: engine, events: continuation)
            // Auto-Lock would otherwise end a recording after 30 seconds without a touch.
            UIApplication.shared.isIdleTimerDisabled = true
            return stream
        } catch {
            stop()
            deactivateSession()
            throw error
        }
    }

    @discardableResult
    func stop() -> Double {
        guard let engine else { return 0 }
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        let seconds = writer?.close() ?? 0
        events?.finish()
        self.engine = nil
        writer = nil
        events = nil
        UIApplication.shared.isIdleTimerDisabled = false
        deactivateSession()
        return seconds
    }

    private func deactivateSession() {
        // Lets music or a podcast that was playing carry on.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Nonisolated so the tap's closure isn't tied to the main actor: it runs on an audio thread.
    nonisolated private static func installTap(
        on node: AVAudioInputNode, format: AVAudioFormat, writer: RecordingWriter
    ) {
        node.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            writer.write(buffer)
        }
    }

    private func observeInterruptions(
        of engine: AVAudioEngine, events: AsyncStream<RecordingEvent>.Continuation
    ) {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(
                forName: AVAudioSession.interruptionNotification, object: nil, queue: nil
            ) { note in
                let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                if raw == AVAudioSession.InterruptionType.began.rawValue { events.yield(.interrupted) }
            },
            // The engine stops itself when the microphone changes, such as AirPods disconnecting.
            center.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
            ) { _ in events.yield(.interrupted) },
            center.addObserver(
                forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil
            ) { _ in events.yield(.interrupted) },
        ]
    }
}

/// Writes microphone buffers to an AAC file. The lock guards everything, because buffers
/// arrive on an audio thread while `close()` is called from the main thread.
nonisolated final class RecordingWriter: @unchecked Sendable {
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var frames: AVAudioFramePosition = 0
    private let sampleRate: Double
    private let events: AsyncStream<RecordingEvent>.Continuation
    private let onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?

    init(
        url: URL,
        format: AVAudioFormat,
        events: AsyncStream<RecordingEvent>.Continuation,
        onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    ) throws {
        file = try AVAudioFile(
            forWriting: url,
            settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: format.sampleRate,
                AVNumberOfChannelsKey: format.channelCount,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ],
            commonFormat: format.commonFormat,
            interleaved: format.isInterleaved
        )
        sampleRate = format.sampleRate
        self.events = events
        self.onBuffer = onBuffer
    }

    func write(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        guard let file else { return }
        do {
            try file.write(from: buffer)
        } catch {
            // Most likely a full disk. Keep what was already written.
            events.yield(.interrupted)
            return
        }
        frames += AVAudioFramePosition(buffer.frameLength)
        onBuffer?(buffer)
        events.yield(.progress(
            seconds: Double(frames) / sampleRate, level: Self.level(of: buffer)
        ))
    }

    func close() -> Double {
        lock.lock()
        defer { lock.unlock() }
        file?.close()
        file = nil
        return Double(frames) / sampleRate
    }

    /// Loudness from 0 (about -50 dB, a quiet room) to 1 (full scale).
    static func level(of buffer: AVAudioPCMBuffer) -> Double {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) {
            let sample = samples[index * buffer.stride]
            sum += sample * sample
        }
        let rms = Double((sum / Float(buffer.frameLength)).squareRoot())
        guard rms > 0 else { return 0 }
        return min(max((20 * log10(rms) + 50) / 50, 0), 1)
    }
}
