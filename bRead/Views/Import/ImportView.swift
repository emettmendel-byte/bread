import SwiftData
import SwiftUI

/// The import sheet: what will be added, progress, then what happened.
struct ImportView: View {
    let importer: LibraryImporter
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                switch importer.phase {
                case .ready: ImportPreviewSections(importer: importer)
                case .importing: ImportProgressSection(importer: importer)
                case .finished(let ending): ImportResultSections(importer: importer, ending: ending)
                }
            }
            .animation(.bread, value: importer.phase)
            .navigationTitle(importer.file.source.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(importer.phase == .importing)
        .sensoryFeedback(trigger: importer.phase) { _, phase in
            switch phase {
            case .ready: nil
            case .importing: .impact(weight: .light)
            case .finished(.complete): .success
            case .finished: .warning
            }
        }
        // iOS suspends the app when the screen locks, which would stall a long import.
        .onChange(of: importer.phase) { _, phase in
            UIApplication.shared.isIdleTimerDisabled = phase == .importing
        }
        .onDisappear {
            importer.cancel()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        switch importer.phase {
        case .ready:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if importer.pending.isEmpty {
                    Button("Done") { dismiss() }
                } else {
                    Button("Import") { importer.start() }
                }
            }
        case .importing:
            ToolbarItem(placement: .cancellationAction) {
                Button("Stop") { importer.cancel() }
            }
        case .finished:
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}

private struct ImportPreviewSections: View {
    let importer: LibraryImporter

    var body: some View {
        if importer.pending.isEmpty {
            Section {
                ContentUnavailableView(
                    "Nothing new to import",
                    systemImage: "checkmark.circle",
                    description: Text("This file has no books to add to your library.")
                )
            }
        } else {
            Section {
                CountRow("Currently Reading", systemImage: "book", count: importer.pendingCount(.reading))
                CountRow("Finished", systemImage: "checkmark.circle", count: importer.pendingCount(.finished))
                CountRow("Want to Read", systemImage: "bookmark", count: importer.pendingCount(.wantToRead))
            } header: {
                Text("^[\(importer.pending.count) book](inflect: true) to add")
            } footer: {
                if let duration {
                    Text("bRead looks up each book on Open Library, about one a second, so this will take at least \(duration). Ratings and reviews aren't imported.")
                } else {
                    Text("bRead looks up each book on Open Library. Ratings and reviews aren't imported.")
                }
            }
        }

        if importer.alreadyInLibrary + importer.repeatedInFile + importer.file.otherShelfCount > 0 {
            Section {
                if importer.alreadyInLibrary > 0 {
                    CountRow("Already in your library", systemImage: "books.vertical", count: importer.alreadyInLibrary)
                }
                if importer.repeatedInFile > 0 {
                    CountRow("Repeated in this file", systemImage: "doc.on.doc", count: importer.repeatedInFile)
                }
                if importer.file.otherShelfCount > 0 {
                    CountRow("On other shelves", systemImage: "tray", count: importer.file.otherShelfCount)
                }
            } header: {
                Text("Won't be added")
            } footer: {
                if importer.file.otherShelfCount > 0 {
                    Text("Other shelves are ones bRead doesn't have, such as did not finish.")
                }
            }
        }
    }

    /// The shortest the import can take, in whole minutes. Nil when that is under a minute.
    private var duration: String? {
        let minutes = importer.minimumDuration.components.seconds / 60
        guard minutes > 0 else { return nil }
        return Duration.seconds(minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}

private struct ImportProgressSection: View {
    let importer: LibraryImporter

    var body: some View {
        Section {
            ProgressView(value: Double(importer.completed), total: Double(max(importer.total, 1))) {
                Text("Adding your books")
            } currentValueLabel: {
                Text("\(importer.completed) of \(importer.total)")
                    .monospacedDigit()
            }
            .padding(.vertical, 8)
        } footer: {
            Text("Keep bRead open until this finishes. If you stop, the books added so far stay in your library.")
        }
    }
}

private struct ImportResultSections: View {
    let importer: LibraryImporter
    let ending: LibraryImporter.Ending

    var body: some View {
        Section {
            CountRow("Added", systemImage: "checkmark.circle", count: importer.added)
            if importer.alreadyInLibrary > 0 {
                CountRow("Already in your library", systemImage: "books.vertical", count: importer.alreadyInLibrary)
            }
            if importer.repeatedInFile > 0 {
                CountRow("Repeated in the file", systemImage: "doc.on.doc", count: importer.repeatedInFile)
            }
            if importer.file.otherShelfCount > 0 {
                CountRow("Skipped, on other shelves", systemImage: "tray", count: importer.file.otherShelfCount)
            }
            if !importer.pending.isEmpty {
                CountRow("Not added yet", systemImage: "clock", count: importer.pending.count)
            }
        } header: {
            Text(title)
        } footer: {
            if let explanation { Text(explanation) }
        }

        if !importer.pending.isEmpty {
            Section {
                Button(ending == .cancelled ? "Continue" : "Try again", systemImage: "arrow.clockwise") {
                    importer.start()
                }
                if ending == .connectionLost {
                    Button("Add without Open Library", systemImage: "plus") {
                        importer.addPendingWithoutMatching()
                    }
                }
            } footer: {
                if ending == .connectionLost {
                    Text("Books added without Open Library have no cover.")
                }
            }
        }

        if !importer.unmatched.isEmpty {
            Section {
                ForEach(importer.unmatched, id: \.self) { book in
                    VStack(alignment: .leading) {
                        Text(book.title)
                        Text(book.authors.isEmpty ? "Unknown author" : book.authors.formatted(.list(type: .and)))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Added without a match (\(importer.unmatched.count))")
            } footer: {
                Text("These are in your library with the details from your export, but no cover.")
            }
        }
    }

    private var title: String {
        switch ending {
        case .complete: "Import finished"
        case .cancelled: "Import stopped"
        case .connectionLost, .saveFailed: "Import not finished"
        }
    }

    private var explanation: String? {
        switch ending {
        case .complete: nil
        case .cancelled: "You can continue now, or import the same file again later. Books already added are skipped."
        case .connectionLost: "Some books couldn't be looked up on Open Library. Check your connection and try again."
        case .saveFailed: "bRead couldn't save to your library. Make sure your iPhone has free space, then try again."
        }
    }
}

private struct CountRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let count: Int

    init(_ title: LocalizedStringKey, systemImage: String, count: Int) {
        self.title = title
        self.systemImage = systemImage
        self.count = count
    }

    var body: some View {
        LabeledContent {
            Text(count, format: .number)
                .monospacedDigit()
        } label: {
            Label(title, systemImage: systemImage)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Before importing") {
    let csv = """
    Book Id,Title,Author,Exclusive Shelf
    1,An Example Book,Ann Author,read
    2,Another Example,Bo Writer,to-read
    """
    let container = PreviewData.container()
    ImportView(importer: try! LibraryImporter(
        file: ImportFile(data: Data(csv.utf8)),
        context: container.mainContext,
        lookup: BookLookup(byISBN: { _ in nil }, search: { _ in [] }, interval: .seconds(1), backoff: [])
    ))
}
#endif
