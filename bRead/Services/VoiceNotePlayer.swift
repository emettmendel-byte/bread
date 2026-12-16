import AVFoundation
import Observation

/// Plays one voice note recording.
@Observable
final class VoiceNotePlayer {
    enum State {
        case notLoaded, ready, missing, failed
    }

    private(set) var state = State.notLoaded
    private(set) var isPlaying = false
    /// Set when a readable recording didn't start, such as during a phone call. Playing again retries.
    private(set) var playbackFailed = false
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Task<Void, Never>?

    func load(_ url: URL) {
        guard state != .ready else { return }
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else {
            state = .missing
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            self.player = player
            duration = player.duration
            state = .ready
        } catch {
            state = .failed
        }
    }

    func togglePlayback() {
        if isPlaying { pause() } else { play() }
    }

    func play() {
        guard let player, !isPlaying else { return }
        playbackFailed = false
        do {
            // Playback, not ambient, so the note is heard with the silent switch on.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
        } catch {
            playbackFailed = true
            return
        }
        guard player.play() else {
            playbackFailed = true
            return
        }
        isPlaying = true
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                self.tick()
            }
        }
    }

    func pause() {
        guard isPlaying else { return }
        player?.pause()
        currentTime = player?.currentTime ?? 0
        endPlayback()
    }

    /// Stops and returns to the start.
    func stop() {
        player?.stop()
        player?.currentTime = 0
        currentTime = 0
        if isPlaying { endPlayback() }
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        // Seeking to the exact end makes AVAudioPlayer wrap around.
        let target = min(max(time, 0), max(duration - 0.05, 0))
        player.currentTime = target
        currentTime = target
    }

    /// Also notices when the player stopped by itself: at the end, or for a phone call.
    private func tick() {
        guard let player else { return }
        currentTime = player.currentTime
        if !player.isPlaying { endPlayback() }
    }

    private func endPlayback() {
        ticker?.cancel()
        ticker = nil
        isPlaying = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
