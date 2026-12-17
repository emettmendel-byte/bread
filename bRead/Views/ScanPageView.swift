import AVFoundation
import SwiftUI

/// Photographs a page number, then asks the reader to confirm or correct it.
struct ScanPageView: View {
    let startPage: Int?
    let pageCount: Int?
    /// Called with the number the reader confirmed.
    let onConfirm: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var camera: CameraState = .checking
    @State private var phase: Phase = .aiming
    @State private var feed = PageTextFeed()

    private enum CameraState {
        case checking, ready, unsupported, denied, unavailable
    }

    private enum Phase: Equatable {
        case aiming
        case nothingFound
        case found([Int])

        var isFound: Bool {
            if case .found = self { true } else { false }
        }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Scan Page Number")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
                .task { await prepareCamera() }
                .sensoryFeedback(trigger: phase) { _, new in
                    switch new {
                    case .found: .success
                    case .nothingFound: .warning
                    case .aiming: nil
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch camera {
        case .checking:
            ProgressView("Starting the camera…")
        case .ready:
            PageTextScanner(
                feed: feed,
                isScanning: !phase.isFound,
                onTap: read,
                onUnavailable: { camera = .unavailable }
            )
            .ignoresSafeArea()
            .safeAreaInset(edge: .bottom) { card }
        case .unsupported:
            unavailable("Scanning isn't available", "This device can't read text with its camera. Type the page number instead.")
        case .unavailable:
            unavailable("The camera stopped", "Another app may be using it. Try again, or type the page number instead.") {
                Button("Try Again") { Task { await prepareCamera() } }
            }
        case .denied:
            unavailable("Camera access is off", "Allow camera access in Settings, or type the page number instead.") {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        }
    }

    private func unavailable(
        _ title: String,
        _ detail: String,
        @ViewBuilder action: () -> some View = { EmptyView() }
    ) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "camera.viewfinder")
        } description: {
            Text(detail)
        } actions: {
            action()
            Button("Type It Instead") { dismiss() }
        }
    }

    private var card: some View {
        Group {
            if case .found(let pages) = phase {
                ConfirmPageCard(pages: pages, startPage: startPage, pageCount: pageCount) { page in
                    onConfirm(page)
                    dismiss()
                } onRetake: {
                    feed.lines = []
                    phase = .aiming
                }
            } else {
                VStack(spacing: 14) {
                    Text(phase == .nothingFound
                        ? "No page number found. Move closer and hold steady, or tap the number."
                        : "Fit the page number in view, then read it. You can also tap the number.")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        read(feed.lines)
                    } label: {
                        Label("Read Page Number", systemImage: "camera")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
        .animation(.bread, value: phase)
    }

    private func read(_ lines: [PageNumber.Line]) {
        let pages = PageNumber.candidates(in: lines, startPage: startPage, pageCount: pageCount)
        phase = pages.isEmpty ? .nothingFound : .found(Array(pages.prefix(3)))
    }

    private func prepareCamera() async {
        guard PageTextScanner.isSupported else {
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
}

/// Shows the number that was read, editable, with the runners-up one tap away.
struct ConfirmPageCard: View {
    let pages: [Int]
    let startPage: Int?
    let pageCount: Int?
    let onConfirm: (Int) -> Void
    let onRetake: () -> Void

    /// Seeded once from the best match. The reader owns it from then on.
    @State private var text: String
    @FocusState private var isEditing: Bool

    init(
        pages: [Int], startPage: Int?, pageCount: Int?,
        onConfirm: @escaping (Int) -> Void, onRetake: @escaping () -> Void
    ) {
        self.pages = pages
        self.startPage = startPage
        self.pageCount = pageCount
        self.onConfirm = onConfirm
        self.onRetake = onRetake
        _text = State(initialValue: pages.first.map { String($0) } ?? "")
    }

    private var page: Int? { PageNumber.parse(text) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageField(title: "Is this your page?", text: $text, isFocused: $isEditing)

            if let page, let warning = PageNumber.warning(for: page, startPage: startPage, pageCount: pageCount) {
                PageWarning(warning: warning)
            }

            let others = pages.filter { $0 != page }
            if !others.isEmpty {
                HStack {
                    Text("Or")
                        .foregroundStyle(.secondary)
                    ForEach(others, id: \.self) { other in
                        Button(String(other)) { text = String(other) }
                            .buttonStyle(.bordered)
                            .accessibilityLabel("Page \(other)")
                    }
                }
                .font(.subheadline)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { buttons }
                VStack(spacing: 12) { buttons }
            }
            .controlSize(.large)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        Button(action: onRetake) {
            Text("Scan Again")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        Button {
            if let page { onConfirm(page) }
        } label: {
            Text("Use Page")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(page == nil)
    }
}

#Preview("No camera") {
    ScanPageView(startPage: 212, pageCount: 658) { _ in }
}

#Preview("Confirm") {
    ConfirmPageCard(pages: [231, 12], startPage: 212, pageCount: 658) { _ in } onRetake: {}
        .padding()
}
