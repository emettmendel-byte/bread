import SwiftData
import SwiftUI

/// Set a book's current page and page count by hand, or start reading it. Present with `.sheet`.
struct BookPagesView: View {
    let book: Book
    /// Called after the sheet is asked to close, so the caller can open the reading session.
    let onRead: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<ReadingSession> { $0.endedAt == nil })
    private var runningSessions: [ReadingSession]

    /// Seeded once from the book. Nothing is written back until Save.
    @State private var entry: PageEntry
    @State private var saves = 0
    @FocusState private var focus: Field?

    private enum Field { case current, count }

    init(book: Book, onRead: @escaping () -> Void) {
        self.book = book
        self.onRead = onRead
        _entry = State(initialValue: PageEntry(currentPage: book.currentPage, pageCount: book.pageCount))
    }

    /// Another book being timed now. Starting a session for this one pauses it.
    private var bookToBePaused: Book? {
        guard book.activeSession == nil else { return nil }
        return runningSessions.first { !$0.isPaused }?.book
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    BookRowContent(title: book.title, authorLine: book.authorLine, coverID: book.coverID)
                        .accessibilityElement(children: .combine)
                }
                Section {
                    pageField("Current page", text: $entry.currentText, field: .current)
                    pageField("Page count", text: $entry.countText, field: .count)
                } header: {
                    Text("Pages")
                } footer: {
                    if let problem = entry.problem {
                        Label(problem, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                    } else {
                        Text("Editions differ, so use the numbers in your copy.")
                    }
                }
                if book.status != .finished {
                    Section {
                        let canRead = entry.problem == nil
                        Button {
                            save()
                            dismiss()
                            onRead()
                        } label: {
                            // Not a `Label`: a Form keeps its icon in the accent color even when disabled.
                            HStack(spacing: 8) {
                                Image(systemName: book.readButtonSymbol)
                                    .accessibilityHidden(true)
                                Text(book.readButtonTitle)
                            }
                            .foregroundStyle(canRead ? Color.accentColor : Color.secondary)
                        }
                        .disabled(!canRead)
                    } footer: {
                        if let bookToBePaused {
                            Text("This pauses your session for \(bookToBePaused.title).")
                        }
                    }
                }
            }
            .animation(.bread, value: entry.problem)
            .navigationTitle("Your Progress")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                        dismiss()
                    }
                    .disabled(entry.problem != nil)
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: saves)
        }
    }

    private func pageField(_ title: String, text: Binding<String>, field: Field) -> some View {
        LabeledContent(title) {
            TextField(title, text: text, prompt: Text("Unknown"))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .focused($focus, equals: field)
        }
        .contentShape(.rect)
        .onTapGesture { focus = field }
    }

    private func save() {
        guard entry.problem == nil else { return }
        withAnimation(.bread) {
            book.currentPage = entry.currentPage
            book.pageCount = entry.pageCount
        }
        saves += 1
    }
}

extension Book {
    var readButtonTitle: String {
        if activeSession != nil { return "Return to Session" }
        return sessions.isEmpty ? "Start Reading" : "Continue Reading"
    }

    var readButtonSymbol: String {
        activeSession == nil ? "play.fill" : "timer"
    }
}

#if DEBUG
#Preview {
    let container = PreviewData.container()
    let dune = try! container.mainContext.fetch(FetchDescriptor<Book>(sortBy: [SortDescriptor(\.title)]))[0]
    BookPagesView(book: dune, onRead: {})
        .modelContainer(container)
}
#endif
