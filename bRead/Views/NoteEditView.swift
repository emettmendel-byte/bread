import SwiftData
import SwiftUI

/// Edits a note's title and points. Present with `.sheet`.
struct NoteEditView: View {
    let note: SessionNote

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    /// Seeded once from the note; only written back on Save.
    @State private var draft: NoteDraft
    @State private var isConfirmingDiscard = false
    @State private var saveFailed = false
    @State private var saveCount = 0
    @FocusState private var focusedPoint: UUID?

    init(note: SessionNote) {
        self.note = note
        _draft = State(initialValue: NoteDraft(note: note))
    }

    private var hasChanges: Bool { draft.hasChanges(from: note) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Title", text: $draft.title, axis: .vertical)
                }
                Section("Your Thoughts") {
                    ForEach($draft.points) { $point in
                        TextField("Thought", text: $point.text, axis: .vertical)
                            .focused($focusedPoint, equals: point.id)
                    }
                    .onDelete { draft.points.remove(atOffsets: $0) }
                    Button("Add Thought", systemImage: "plus", action: addPoint)
                }
            }
            .navigationTitle("Edit Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if hasChanges { isConfirmingDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog("Discard your changes?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                        Button("Discard Changes", role: .destructive) { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!draft.canSave || !hasChanges)
                }
            }
            .alert("Couldn't save your changes", isPresented: $saveFailed) {} message: {
                Text("Your edits are still here. Try again.")
            }
        }
        .interactiveDismissDisabled(hasChanges)
        .sensoryFeedback(.success, trigger: saveCount)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func addPoint() {
        let point = NoteDraft.Point(text: "")
        withAnimation(.bread) { draft.points.append(point) }
        focusedPoint = point.id
    }

    private func save() {
        do {
            try context.save(draft, to: note)
            saveCount += 1
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

#if DEBUG
#Preview {
    let container = PreviewData.container()
    let note = try! container.mainContext.fetch(FetchDescriptor<SessionNote>())[0]
    NoteEditView(note: note)
        .modelContainer(container)
}
#endif
