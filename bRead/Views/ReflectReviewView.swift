import SwiftUI

/// The draft note: the reader checks and edits it before Done.
struct ReflectReviewView: View {
    @Bindable var model: ReflectModel
    @State private var isConfirmingRestart = false
    @FocusState private var focus: Field?

    private enum Field: Hashable {
        case point(ReflectModel.Point.ID), transcript
    }

    var body: some View {
        Form {
            if let notice {
                Section {
                    Label(notice.text, systemImage: notice.symbol)
                        .font(.subheadline)
                        .symbolRenderingMode(.hierarchical)
                    if model.transcriptProblem == .failed, model.transcript.isEmpty {
                        Button("Try Again", systemImage: "arrow.clockwise", action: model.retryTranscription)
                    }
                }
            }

            Section("Title") {
                TextField("Title", text: $model.title, prompt: Text("Your main thought"), axis: .vertical)
                    .font(.title3)
                    .fontDesign(.serif)
                    .bold()
            }

            Section {
                ForEach($model.points) { $point in
                    TextField("Thought", text: $point.text, prompt: Text("One thought"), axis: .vertical)
                        .focused($focus, equals: .point(point.id))
                }
                .onDelete { model.points.remove(atOffsets: $0) }
                Button("Add Thought", systemImage: "plus") {
                    focus = .point(model.addPoint())
                }
            } header: {
                Text("Your Thoughts")
            } footer: {
                if let summaryNotice { Text(summaryNotice) }
            }

            Section {
                TextField(
                    "Transcript", text: $model.transcript,
                    prompt: Text("What stuck with you?"), axis: .vertical
                )
                .lineLimit(3...)
                .focused($focus, equals: .transcript)
                if model.canRewriteNote {
                    Button(
                        model.outcome == nil && !model.isRedo ? "Write Note from This" : "Rewrite Note from This",
                        systemImage: "text.badge.checkmark"
                    ) {
                        focus = nil
                        model.rewriteNote()
                    }
                }
            } header: {
                Text(model.hasAudio ? "Transcript" : "In Your Words")
            } footer: {
                if model.isRedo, model.canRewriteNote {
                    Text("Edit what you \(model.hasAudio ? "said" : "wrote"), then rewrite the note from it, or record again.")
                } else if model.hasAudio, model.transcriptProblem == nil {
                    Text("Transcribed on your iPhone. Fix anything it misheard.")
                }
            }

            Section {
                if model.hasAudio {
                    if let seconds = model.audioSeconds {
                        LabeledContent("Recording", value: clock(seconds))
                    }
                    Button("Record Again", systemImage: "arrow.counterclockwise") {
                        isConfirmingRestart = true
                    }
                } else {
                    Button("Record Instead", systemImage: "mic") {
                        if model.hasSomethingToLose { isConfirmingRestart = true } else { recordAgain() }
                    }
                }
            }
            .confirmationDialog(
                model.hasAudio ? "Discard this voice note?" : "Discard this note?",
                isPresented: $isConfirmingRestart, titleVisibility: .visible
            ) {
                Button("Discard and Record", role: .destructive, action: recordAgain)
                Button("Keep", role: .cancel) {}
            } message: {
                Text(model.isRedo
                    ? "Your saved note is only replaced when you tap Done."
                    : "The note you have now will be deleted.")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            // Typing from scratch: go straight to the keyboard.
            if !model.hasAudio, model.transcript.isEmpty { focus = .transcript }
        }
    }

    private func recordAgain() {
        model.startOver()
        model.startRecording()
    }

    private var notice: (text: String, symbol: String)? {
        switch model.transcriptProblem {
        case .failed:
            ("Your recording is saved, but it couldn't be transcribed. Try again, or type what you said.", "exclamationmark.triangle")
        case .unsupportedLanguage:
            ("Your recording is saved, but your iPhone can't transcribe your language yet. You can type what you said.", "character.bubble")
        case .nothingHeard:
            ("No words were heard in this recording. Record again, or type your thoughts.", "waveform.slash")
        case nil where model.wasInterrupted:
            ("The recording was interrupted. Everything up to that point was kept.", "phone.down")
        case nil where model.reachedLimit:
            ("Recording stopped at the 2-minute limit.", "timer")
        case nil:
            nil
        }
    }

    private var summaryNotice: String? {
        switch model.outcome {
        case .unavailable(_, .turnedOff):
            "Turn on Apple Intelligence in Settings to have points written for you. For now, the title is your first words."
        case .unavailable(_, .modelDownloading):
            "Apple Intelligence is still getting ready, so the title is your first words."
        case .unavailable:
            "This iPhone doesn't support Apple Intelligence, so the title is your first words."
        case .failed:
            "Points couldn't be written this time, so the title is your first words."
        case .written:
            "Written on your iPhone from what you \(model.hasAudio ? "said" : "wrote"). Check that it's right."
        case .tooShort, nil:
            nil
        }
    }
}
