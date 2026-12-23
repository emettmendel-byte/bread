import SwiftUI

/// Typing instead of recording: the reader types or dictates their thoughts, and the note is
/// written from them the same way it is from a voice note.
struct ReflectTypingView: View {
    @Bindable var model: ReflectModel
    @FocusState private var isTyping: Bool
    @State private var isConfirmingRecord = false

    var body: some View {
        Form {
            Section {
                TextField(
                    "Your thoughts", text: $model.transcript,
                    prompt: Text("What stuck with you?"), axis: .vertical
                )
                .lineLimit(6...)
                .focused($isTyping)
            } header: {
                Text("In Your Words")
            } footer: {
                Text("Type or dictate a few sentences. Your iPhone turns them into a title and your thoughts, and you can check them before saving.")
            }

            Section {
                Button("Write Note", systemImage: "text.badge.checkmark") {
                    isTyping = false
                    model.writeNote()
                }
                .disabled(!model.canWriteNote)
                Button("Write the Title and Thoughts Myself", systemImage: "pencil", action: model.writeItMyself)
            }

            Section {
                Button("Record Instead", systemImage: "mic") {
                    if model.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        record()
                    } else {
                        isConfirmingRecord = true
                    }
                }
            }
            .confirmationDialog("Discard what you typed?", isPresented: $isConfirmingRecord, titleVisibility: .visible) {
                Button("Discard and Record", role: .destructive, action: record)
                Button("Keep", role: .cancel) {}
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear { isTyping = true }
    }

    private func record() {
        model.startOver()
        model.startRecording()
    }
}
