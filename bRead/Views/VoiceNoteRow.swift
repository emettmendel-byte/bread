import AVFoundation
import Combine
import SwiftUI

/// Plays a voice note inside a list. Stops when its screen goes away.
struct VoiceNoteRow: View {
    let url: URL
    /// Length saved with the note, shown until the file is loaded.
    let savedDuration: TimeInterval?

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var player = VoiceNotePlayer()

    private var hasStarted: Bool { player.isPlaying || player.currentTime > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch player.state {
            case .missing:
                unavailable("The audio file is no longer on this iPhone.")
            case .failed:
                unavailable("The audio file can't be read.")
            case .notLoaded, .ready:
                playButton
                if hasStarted { scrubber }
                if player.playbackFailed {
                    Text("Playback didn't start. Try again.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .animation(.bread, value: hasStarted)
        .sensoryFeedback(.impact(weight: .light), trigger: player.isPlaying)
        .onAppear { player.load(url) }
        .onDisappear { player.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { player.pause() }
        }
        // Don't switch to the speaker out loud when headphones are unplugged.
        .onReceive(
            NotificationCenter.default
                .publisher(for: AVAudioSession.routeChangeNotification)
                .receive(on: DispatchQueue.main)
        ) { notification in
            let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                player.pause()
            }
        }
    }

    private var playButton: some View {
        Button {
            player.togglePlayback()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .contentTransition(.symbolEffect(.replace))
                // The time goes underneath when large text leaves no room beside the label.
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    Text("Voice Note")
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(timeText)
                        .monospacedDigit()
                        .foregroundStyle(Color.secondary)
                }
                .multilineTextAlignment(.leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .disabled(player.state != .ready)
        .accessibilityLabel(player.isPlaying ? "Pause voice note" : "Play voice note")
        .accessibilityValue(Self.spoken(length))
    }

    private var scrubber: some View {
        Slider(
            value: Binding(get: { player.currentTime }, set: { player.seek(to: $0) }),
            in: 0...max(player.duration, 0.1)
        )
        .accessibilityLabel("Position")
        .accessibilityValue("\(Self.spoken(player.currentTime)) of \(Self.spoken(player.duration))")
    }

    private func unavailable(_ reason: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Voice note unavailable")
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "waveform.slash")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var length: TimeInterval {
        player.state == .ready ? player.duration : savedDuration ?? 0
    }

    private var timeText: String {
        hasStarted ? "\(Self.clock(player.currentTime)) / \(Self.clock(length))" : Self.clock(length)
    }

    private static func clock(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: .minuteSecond))
    }

    private static func spoken(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}
