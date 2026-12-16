import SwiftUI

/// The prompt, the live transcript and the record button.
struct ReflectRecordingView: View {
    let session: ReadingSession
    let model: ReflectModel

    private var isRecording: Bool { model.phase == .recording }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        if let summary = session.reflectSummary {
                            Text(summary)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Text("What stuck with you?")
                            .font(.title)
                            .fontDesign(.serif)
                            .bold()
                            .accessibilityAddTraits(.isHeader)
                        Text("Talk for about 30 seconds. bRead writes a note from your thoughts, not from the book.")
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.clear)
                }
                if !model.transcript.isEmpty {
                    Section("Transcript") {
                        Text(model.transcript)
                            .id("transcript")
                    }
                    .headerProminence(.increased)
                }
                Section {
                } footer: {
                    Text("Try a moment you'd reread, a question it raised, or how it made you feel. Your recording is transcribed on your iPhone.")
                }
            }
            .listStyle(.insetGrouped)
            .onChange(of: model.transcript) {
                proxy.scrollTo("transcript", anchor: .bottom)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                if isRecording { RecordingMeter(meter: model.meter) }
                RecordingControls(model: model)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color(.systemGroupedBackground))
        }
    }
}

private struct RecordingControls: View {
    let model: ReflectModel
    @State private var isConfirmingRestart = false
    @ScaledMetric(relativeTo: .title) private var buttonSize = 44.0

    private var isRecording: Bool { model.phase == .recording }

    var body: some View {
        VStack(spacing: 12) {
            Button {
                if isRecording { model.stopRecording() } else { model.startRecording() }
            } label: {
                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.title)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: min(buttonSize, 64), height: min(buttonSize, 64))
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .tint(isRecording ? .red : .accentColor)
            .disabled(model.phase == .starting)
            .accessibilityLabel(isRecording ? "Stop recording" : "Record")

            if isRecording {
                Button("Start Over", systemImage: "arrow.counterclockwise") {
                    isConfirmingRestart = true
                }
                .confirmationDialog(
                    "Discard this voice note?", isPresented: $isConfirmingRestart, titleVisibility: .visible
                ) {
                    Button("Discard and Start Over", role: .destructive) {
                        model.startOver()
                        model.startRecording()
                    }
                    Button("Keep", role: .cancel) {}
                }
            } else {
                Button("Type Instead", systemImage: "keyboard", action: model.typeInstead)
                    .disabled(model.phase == .starting)
            }
        }
    }
}

/// Loudness bars and the timer. Reads only the meter, so nothing else redraws with it.
private struct RecordingMeter: View {
    let meter: LevelMeter

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(0..<LevelMeter.barCount, id: \.self) { index in
                    Capsule()
                        .fill(index < meter.levels.count ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                        .frame(width: 4, height: height(at: index))
                }
            }
            .frame(height: 40)
            .animation(.bread, value: meter.levels)
            .accessibilityHidden(true)

            HStack(spacing: 4) {
                Text(clock(meter.seconds))
                    .fontWeight(.semibold)
                Text(isPastTarget ? "· stops at \(clock(ReflectModel.maxSeconds))" : "of \(clock(ReflectModel.targetSeconds))")
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Recording time")
            .accessibilityValue(
                Duration.seconds(meter.seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide, fractionalPart: .hide))
            )
        }
    }

    private var isPastTarget: Bool { meter.seconds > ReflectModel.targetSeconds }

    private func height(at index: Int) -> Double {
        index < meter.levels.count ? 6 + 34 * meter.levels[index] : 6
    }
}

/// "0:18"
func clock(_ seconds: Double) -> String {
    Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: .minuteSecond))
}

extension ReadingSession {
    /// "24 minutes of Dune, pages 212–231". Leaves out whatever wasn't logged.
    var reflectSummary: String? {
        guard let book else { return nil }
        let minutes = Int(duration(at: endedAt ?? .now) / 60)
        let time = switch minutes {
        case 0: "Less than a minute"
        case 1: "1 minute"
        default: "\(minutes) minutes"
        }
        guard let startPage, let endPage, endPage >= startPage else { return "\(time) of \(book.title)" }
        let pages = startPage == endPage ? "page \(startPage)" : "pages \(startPage)–\(endPage)"
        return "\(time) of \(book.title), \(pages)"
    }
}
