import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct YouView: View {
    @Environment(\.modelContext) private var context

    @State private var isPickingFile = false
    @State private var isReading = false
    @State private var importer: LibraryImporter?
    @State private var readError: ImportFile.ReadError?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        isPickingFile = true
                    } label: {
                        HStack {
                            Label("Choose an Export File", systemImage: "square.and.arrow.down")
                            if isReading {
                                Spacer()
                                ProgressView()
                                    .accessibilityLabel("Reading the file")
                            }
                        }
                    }
                    .disabled(isReading)
                } header: {
                    Text("Import")
                } footer: {
                    Text("Bring your shelves from Goodreads or StoryGraph. Export your library as a CSV file on their website, save it to Files, then choose it here.")
                }

                Section {
                    Link(destination: URL(string: "https://www.goodreads.com/review/import")!) {
                        Label("Export from Goodreads", systemImage: "arrow.up.right.square")
                    }
                    Link(destination: URL(string: "https://app.thestorygraph.com")!) {
                        Label("Open StoryGraph", systemImage: "arrow.up.right.square")
                    }
                } footer: {
                    Text("On StoryGraph, the export is in your account settings.")
                }
            }
            .navigationTitle("You")
            .fileImporter(
                isPresented: $isPickingFile,
                allowedContentTypes: [.commaSeparatedText, .plainText]
            ) { result in
                switch result {
                case .success(let url): Task { await read(url) }
                case .failure: readError = .unreadable
                }
            }
            .sheet(item: $importer) { ImportView(importer: $0) }
            .alert(
                isPresented: Binding(get: { readError != nil }, set: { if !$0 { readError = nil } }),
                error: readError
            ) { _ in
                Button("Choose Another File") { isPickingFile = true }
                Button("Cancel", role: .cancel) {}
            } message: { error in
                Text(error.recoverySuggestion ?? "")
            }
        }
    }

    private func read(_ url: URL) async {
        isReading = true
        defer { isReading = false }
        do {
            importer = try LibraryImporter(file: try await ImportFile.read(from: url), context: context)
        } catch {
            readError = error as? ImportFile.ReadError ?? .unreadable
        }
    }
}

#if DEBUG
#Preview {
    YouView()
        .modelContainer(PreviewData.container())
}
#endif
