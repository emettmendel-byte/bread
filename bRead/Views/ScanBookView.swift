import AVFoundation
import SwiftData
import SwiftUI

/// Scan a book's barcode, look it up on Open Library and add it to Currently Reading.
struct ScanBookView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query private var library: [Book]

    @State private var camera: CameraState = .checking
    @State private var phase: Phase = .scanning

    enum CameraState {
        case checking, ready, unsupported, denied
    }

    enum Phase: Equatable {
        case scanning
        case lookingUp(isbn: String)
        case found(BookSearchResult, isbn: String)
        case notFound(isbn: String)
        case failed(isbn: String)
        case added(title: String)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                switch camera {
                case .checking:
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .ready:
                    BarcodeScannerView(
                        isScanning: phase == .scanning,
                        onISBN: { isbn in Task { await lookUp(isbn) } },
                        onUnavailable: { camera = .denied }
                    )
                    .ignoresSafeArea()
                    statusCard
                case .unsupported:
                    ContentUnavailableView(
                        "Scanning isn't available",
                        systemImage: "barcode.viewfinder",
                        description: Text("Barcode scanning needs a camera. Run bRead on your iPhone to scan, or use search instead.")
                    )
                case .denied:
                    ContentUnavailableView {
                        Label("Camera access is off", systemImage: "camera.fill")
                    } description: {
                        Text("Allow camera access in Settings to scan book barcodes.")
                    } actions: {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                }
            }
            .navigationTitle("Scan a book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await prepareCamera() }
            .sensoryFeedback(trigger: phase) { _, new in
                switch new {
                case .found, .added: .success
                case .notFound, .failed: .warning
                default: nil
                }
            }
        }
    }

    // MARK: Status card

    private var statusCard: some View {
        VStack(spacing: 14) {
            switch phase {
            case .scanning:
                Label("Point the camera at the barcode on the back cover.", systemImage: "barcode.viewfinder")
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)

            case .lookingUp(let isbn):
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Looking up ISBN \(isbn)…")
                        .font(.subheadline)
                    Spacer()
                }

            case .found(let result, let isbn):
                BookRowContent(
                    title: result.title,
                    authorLine: result.authorLine,
                    coverID: result.coverID,
                    detail: result.firstPublishYear.map { String($0) }
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                if isInLibrary(result) {
                    Label("Already in your library", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.tint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    scanAnotherButton(prominent: true)
                } else {
                    Button {
                        add(result, isbn: isbn)
                    } label: {
                        Label("Add to Currently Reading", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    scanAnotherButton(prominent: false)
                }

            case .notFound(let isbn):
                message(
                    "No book found",
                    detail: "Open Library doesn't have ISBN \(isbn). Try searching by title instead.",
                    systemImage: "questionmark.circle"
                )
                scanAnotherButton(prominent: true)

            case .failed(let isbn):
                message(
                    "Couldn't look it up",
                    detail: "Check your connection and try again.",
                    systemImage: "wifi.exclamationmark"
                )
                Button {
                    Task { await lookUp(isbn) }
                } label: {
                    Text("Try again").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                scanAnotherButton(prominent: false)

            case .added(let title):
                message(
                    "Added to Currently Reading",
                    detail: title,
                    systemImage: "checkmark.circle.fill"
                )
                .foregroundStyle(.tint)
                HStack {
                    scanAnotherButton(prominent: false)
                    Button {
                        dismiss()
                    } label: {
                        Text("Done").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .padding()
        .animation(.bread, value: phase)
    }

    private func message(_ title: String, detail: String, systemImage: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    @ViewBuilder
    private func scanAnotherButton(prominent: Bool) -> some View {
        let button = Button {
            phase = .scanning
        } label: {
            Text("Scan another").frame(maxWidth: .infinity)
        }
        if prominent {
            button.buttonStyle(.borderedProminent)
        } else {
            button.buttonStyle(.bordered)
        }
    }

    // MARK: Actions

    private func prepareCamera() async {
        guard BarcodeScannerView.isSupported else {
            camera = .unsupported
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            camera = .ready
        case .notDetermined:
            camera = await AVCaptureDevice.requestAccess(for: .video) ? .ready : .denied
        default:
            camera = .denied
        }
    }

    private func lookUp(_ isbn: String) async {
        phase = .lookingUp(isbn: isbn)
        do {
            if let result = try await OpenLibrary.lookup(isbn: isbn) {
                phase = .found(result, isbn: isbn)
            } else {
                phase = .notFound(isbn: isbn)
            }
        } catch {
            phase = .failed(isbn: isbn)
        }
    }

    private func isInLibrary(_ result: BookSearchResult) -> Bool {
        library.contains { $0.openLibraryKey == result.key }
    }

    private func add(_ result: BookSearchResult, isbn: String) {
        guard !isInLibrary(result) else { return }
        context.insert(Book(result: result, isbn: isbn))
        phase = .added(title: result.title)
    }
}

#Preview {
    ScanBookView()
        .modelContainer(for: Book.self, inMemory: true)
}
