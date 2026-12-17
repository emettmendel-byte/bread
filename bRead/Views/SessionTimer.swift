import SwiftUI

/// The running time and, if the reader set one, progress toward their goal.
struct SessionTimer: View {
    let session: ReadingSession
    /// Zero when there is no goal.
    let goalMinutes: Int

    @ScaledMetric(relativeTo: .largeTitle) private var timerSize = 76.0

    var body: some View {
        // Ticks land on whole seconds of reading time. The time shown always comes from the
        // session's dates, so it is right again as soon as the app returns from the background.
        TimelineView(.periodic(from: tickOrigin, by: 1)) { timeline in
            let seconds = Self.wholeSeconds(session.duration(at: timeline.date))
            VStack(spacing: 8) {
                Text(Self.clock(seconds))
                    .font(.system(size: timerSize, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .foregroundStyle(session.isPaused ? .secondary : .primary)
                    .accessibilityLabel(session.isPaused ? "Reading time, paused" : "Reading time")
                    .accessibilityValue(Self.spoken(seconds))
                    .accessibilityAddTraits(.updatesFrequently)
                if session.isPaused {
                    // Not a Label: a List spaces those out as if they were rows.
                    HStack(spacing: 6) {
                        Image(systemName: "pause.fill")
                        Text("Paused")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                }
                if goalMinutes > 0 {
                    goal(seconds: seconds)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var tickOrigin: Date {
        (session.resumedAt ?? session.startedAt).addingTimeInterval(-session.accumulatedSeconds)
    }

    private func goal(seconds: Int) -> some View {
        let fraction = min(Double(seconds) / Double(goalMinutes * 60), 1)
        return VStack(spacing: 16) {
            Text(fraction < 1 ? "of your \(goalMinutes) min goal" : "\(goalMinutes) min goal reached")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ProgressView(value: fraction)
                .accessibilityLabel("Reading goal")
        }
    }

    /// Nudged because a tick meant for exactly 60 s can arrive as 59.9999.
    static func wholeSeconds(_ duration: TimeInterval) -> Int {
        Int(max(0, duration) + 0.05)
    }

    static func clock(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(
            pattern: seconds < 3600 ? .minuteSecond(padMinuteToLength: 2) : .hourMinuteSecond
        ))
    }

    private static func spoken(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}
