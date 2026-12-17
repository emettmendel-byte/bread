import SwiftData
import SwiftUI

/// Times a reading session. Present with `.fullScreenCover`.
///
/// Opening it picks up the book's session in progress or starts a new one. Closing it
/// leaves the timer running.
struct ReadingSessionView: View {
    let book: Book

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var session: ReadingSession?
    @State private var hasOpened = false
    @State private var pageText = ""
    @State private var isScanning = false
    @State private var isConfirmingDiscard = false
    @State private var reflecting: ReadingSession?
    @State private var failure: Failure?
    @FocusState private var isEditingPage: Bool

    /// Minutes per session. Zero means no goal.
    @AppStorage("readingGoalMinutes") private var goalMinutes = 0

    /// A step that couldn't be saved, kept so it can be tried again.
    private enum Failure {
        case start, update, end, discard
    }

    var body: some View {
        NavigationStack {
            Group {
                if let session {
                    content(session)
                } else {
                    Color(.systemGroupedBackground).ignoresSafeArea()
                }
            }
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            guard !hasOpened else { return }
            hasOpened = true
            start()
        }
        .sheet(isPresented: $isScanning) {
            ScanPageView(startPage: session?.startPage, pageCount: book.pageCount) { page in
                pageText = String(page)
            }
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $reflecting, onDismiss: { dismiss() }) { session in
            ReflectView(session: session)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .alert("Couldn't save your session", isPresented: isShowingFailure, presenting: failure) { failure in
            Button("Try Again") { retry(failure) }
            Button("Cancel", role: .cancel) {
                if session == nil { dismiss() }
            }
        } message: { _ in
            Text("Your iPhone may be low on storage.")
        }
    }

    // MARK: Content

    private func content(_ session: ReadingSession) -> some View {
        List {
            Section {
                VStack(spacing: 32) {
                    VStack(spacing: 10) {
                        BookCover(coverID: book.coverID, width: 112)
                        Text(session.startPage.map { "Started on page \($0)" } ?? "No starting page yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    SessionTimer(session: session, goalMinutes: goalMinutes)
                }
                .frame(maxWidth: .infinity)
                // The row clips to rounded corners, which would cut into the goal bar.
                .padding(.bottom, 24)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            }

            Section {
                PageField(title: "Now on page", text: $pageText, isFocused: $isEditingPage) {
                    Button("Scan page number", systemImage: "camera.viewfinder") {
                        isEditingPage = false
                        isScanning = true
                    }
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .buttonStyle(.borderless)
                }
                if let page = session.endPage, let start = session.startPage, page >= start {
                    LabeledContent("Pages this session") {
                        Text(page - start, format: .number)
                            .monospacedDigit()
                    }
                }
            } footer: {
                if let warning = warning(for: session) {
                    PageWarning(warning: warning)
                }
            }

            // At the largest text sizes, pinned buttons would cover the page field.
            if typeSize.isAccessibilitySize {
                Section {
                    controls(session)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if !isEditingPage, !typeSize.isAccessibilitySize {
                controls(session)
                    .padding(.horizontal)
                    .padding(.vertical, 12)
            }
        }
        .animation(.bread, value: session.isPaused)
        .animation(.bread, value: session.endPage)
        .animation(.bread, value: goalMinutes)
        .sensoryFeedback(.impact(weight: .light), trigger: session.isPaused)
        .sensoryFeedback(.impact(weight: .light), trigger: session.isActive)
        .onChange(of: pageText) { _, text in
            // Kept on the session while it runs, so a logged page survives closing the screen.
            guard session.isActive else { return }
            session.endPage = PageNumber.parse(text)
        }
        .onChange(of: isEditingPage) { _, isEditing in
            if !isEditing { save(orFail: .update) }
        }
    }

    private func controls(_ session: ReadingSession) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout { controlButtons(session) }
        .fontWeight(.semibold)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .disabled(!session.isActive)
    }

    @ViewBuilder
    private func controlButtons(_ session: ReadingSession) -> some View {
        Button {
            togglePause(session)
        } label: {
            controlLabel(
                session.isPaused ? "Resume" : "Pause",
                systemImage: session.isPaused ? "play.fill" : "pause.fill"
            )
        }
        .buttonStyle(.glass)
        Button {
            end()
        } label: {
            controlLabel("End Session", systemImage: "stop.fill")
        }
        .buttonStyle(.borderedProminent)
    }

    /// Not a `Label`: a `List` restyles those as row content, even inside a button.
    private func controlLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close and keep timing", systemImage: "chevron.down") { close() }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu("Session options", systemImage: "ellipsis") {
                Picker(selection: $goalMinutes) {
                    Text("Off").tag(0)
                    ForEach([10, 15, 20, 30, 45, 60], id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                } label: {
                    Label("Reading Goal", systemImage: "target")
                }
                .pickerStyle(.menu)
                Button("Discard Session", systemImage: "trash", role: .destructive) {
                    isConfirmingDiscard = true
                }
            }
            .disabled(session?.isActive != true)
            .confirmationDialog(
                "Discard this session?",
                isPresented: $isConfirmingDiscard,
                titleVisibility: .visible
            ) {
                Button("Discard Session", role: .destructive) { discard() }
            } message: {
                Text("Its reading time and page won't be saved.")
            }
        }
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") { isEditingPage = false }
        }
    }

    private func warning(for session: ReadingSession) -> PageNumber.Warning? {
        session.endPage.flatMap {
            PageNumber.warning(for: $0, startPage: session.startPage, pageCount: book.pageCount)
        }
    }

    // MARK: Actions

    private func start() {
        do {
            let opened = try SessionLog.open(book, in: context)
            pageText = opened.endPage.map { String($0) } ?? ""
            session = opened
        } catch {
            failure = .start
        }
    }

    private func togglePause(_ session: ReadingSession) {
        if session.isPaused {
            do {
                try SessionLog.resume(session, in: context)
            } catch {
                failure = .update
            }
        } else {
            session.pause()
            save(orFail: .update)
        }
    }

    private func close() {
        if save(orFail: .update) { dismiss() }
    }

    /// Safe to repeat: ending an ended session does nothing, so a retry only saves again.
    private func end() {
        guard let session else { return }
        isEditingPage = false
        session.end(endPage: PageNumber.parse(pageText))
        if save(orFail: .end) { reflecting = session }
    }

    private func discard() {
        guard let session else { return }
        do {
            try SessionLog.discard(session, in: context)
            // Drop it before the screen closes, so nothing draws a deleted session.
            self.session = nil
            dismiss()
        } catch {
            failure = .discard
        }
    }

    @discardableResult
    private func save(orFail step: Failure) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            failure = step
            return false
        }
    }

    private func retry(_ step: Failure) {
        switch step {
        case .start: start()
        case .update: save(orFail: .update)
        case .end: end()
        case .discard: discard()
        }
    }

    private var isShowingFailure: Binding<Bool> {
        Binding { failure != nil } set: { if !$0 { failure = nil } }
    }
}

#if DEBUG
#Preview {
    let container = PreviewData.container()
    let book = try! container.mainContext.fetch(
        FetchDescriptor<Book>(predicate: #Predicate { $0.title == "Dune" })
    )[0]
    ReadingSessionView(book: book)
        .modelContainer(container)
}
#endif
