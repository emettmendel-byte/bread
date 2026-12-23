import SwiftData
import SwiftUI

/// Records or types the reader's thoughts about an ended session and saves them as a `SessionNote`,
/// or redoes a saved note. Present with `.sheet`; it dismisses itself on Skip or Done.
struct ReflectView: View {
    let session: ReadingSession
    @State private var model: ReflectModel
    @State private var isConfirmingSkip = false
    @State private var saveFailed = false
    @State private var savedCount = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    init(session: ReadingSession) {
        self.init(session: session, model: ReflectModel())
    }

    /// Redoes `note`, which belongs to `session`.
    init(session: ReadingSession, redoing note: SessionNote) {
        self.init(session: session, model: ReflectModel(editing: note))
    }

    /// Tests and previews pass a model with fake services.
    init(session: ReadingSession, model: ReflectModel) {
        self.session = session
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
                .navigationTitle(model.isRedo ? "Redo Note" : "Reflect")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(model.isRedo ? "Cancel" : "Skip") {
                            if model.hasSomethingToLose { isConfirmingSkip = true } else { skip() }
                        }
                        .confirmationDialog(
                            model.isRedo ? "Discard your changes?"
                                : model.recording == nil ? "Discard this note?" : "Discard this voice note?",
                            isPresented: $isConfirmingSkip, titleVisibility: .visible
                        ) {
                            Button(model.isRedo ? "Discard Changes" : "Discard", role: .destructive, action: skip)
                            Button("Keep", role: .cancel) {}
                        } message: {
                            Text(model.isRedo
                                ? "Your note stays as it was saved."
                                : "Your reading time and page are already saved.")
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: save)
                            .buttonStyle(.borderedProminent)
                            .disabled(!model.canSave)
                    }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(model.hasSomethingToLose)
        .animation(.bread, value: model.phase)
        .sensoryFeedback(.impact(weight: .light), trigger: model.phase == .recording)
        .sensoryFeedback(.success, trigger: savedCount)
        .alert("Couldn't save your note", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your note is still here. Free up some storage if your iPhone is full, then tap Done again.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.appMovedToBackground() }
        }
        .onChange(of: model.phase) { _, phase in
            // Not announced while recording: the microphone would pick VoiceOver up.
            if phase == .review {
                AccessibilityNotification.Announcement("Your note is ready to check").post()
            }
        }
        // Covers swiping the sheet away. Does nothing after a save.
        .onDisappear { model.discard() }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .ready, .starting, .recording:
            ReflectRecordingView(session: session, model: model)
        case .transcribing(let download):
            ReflectProgressView(
                title: download == nil ? "Writing down what you said…" : "Getting the speech model…",
                detail: download == nil ? nil : "Apple's speech model downloads once, then works offline. Your recording is safe.",
                fraction: download,
                typeInstead: model.typeInstead
            )
        case .summarizing:
            ReflectProgressView(
                title: "Turning it into a note…", detail: nil, fraction: nil,
                typeInstead: model.typeInstead
            )
        case .typing:
            ReflectTypingView(model: model)
        case .review:
            ReflectReviewView(model: model)
        case .microphoneDenied:
            MicrophoneDeniedView(typeInstead: model.typeInstead)
        case .recordingFailed:
            ContentUnavailableView {
                Label("Couldn't start recording", systemImage: "mic.slash")
            } description: {
                Text("Another app may be using the microphone.")
            } actions: {
                Button("Try Again", action: model.startRecording)
                    .buttonStyle(.borderedProminent)
                Button("Type Instead", action: model.typeInstead)
            }
        }
    }

    private func skip() {
        model.discard()
        dismiss()
    }

    private func save() {
        do {
            try model.save(for: session, in: context)
            savedCount += 1
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

// MARK: - Waiting and denied states

private struct ReflectProgressView: View {
    let title: String
    let detail: String?
    let fraction: Double?
    let typeInstead: () -> Void

    var body: some View {
        ContentUnavailableView {
            if let fraction {
                ProgressView(value: fraction)
                    .frame(maxWidth: 200)
                    .padding(.bottom)
            } else {
                ProgressView()
                    .controlSize(.large)
                    .padding(.bottom)
            }
            Text(title)
        } description: {
            if let detail { Text(detail) }
        } actions: {
            Button("Write It Myself", action: typeInstead)
        }
    }
}

private struct MicrophoneDeniedView: View {
    let typeInstead: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label("Microphone access is off", systemImage: "mic.slash")
        } description: {
            Text("Allow the microphone in Settings to record a voice note, or type your thoughts instead.")
        } actions: {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            Button("Type Instead", action: typeInstead)
        }
    }
}

#if DEBUG
#Preview {
    let container = PreviewData.container()
    let session = try! container.mainContext.fetch(FetchDescriptor<ReadingSession>())[0]
    Color.clear
        .sheet(isPresented: .constant(true)) { ReflectView(session: session) }
        .modelContainer(container)
}
#endif
