import SwiftData
import SwiftUI

/// The book the Library leads with: where the reader is, when they last read, and the way back in.
struct LeadBookRow: View {
    let book: Book
    let onRead: () -> Void
    let onEditPages: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onEditPages) {
                summary
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Updates your page")

            Button(action: onRead) {
                // Not a `Label`: a List tints its icon with the accent color, which vanishes on this button.
                HStack(spacing: 8) {
                    if !typeSize.isAccessibilitySize {
                        Image(systemName: book.readButtonSymbol)
                            .accessibilityHidden(true)
                    }
                    Text(book.readButtonTitle)
                }
                .font(.headline)
                // Past this size the words no longer fit the button and break mid-word.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding(.vertical, 6)
        // Lines the separator up with the titles in the rows below.
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 56 }
    }

    private var summary: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return layout {
            BookCover(coverID: book.coverID, width: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(.headline)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                Text(book.authorLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                VStack(alignment: .leading, spacing: 4) {
                    if let pageLine = book.pageLine {
                        Text(pageLine).monospacedDigit()
                    }
                    if let progress = book.progress {
                        ProgressView(value: progress)
                            .accessibilityLabel("Progress")
                    }
                    sessionLine
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            }
        }
    }

    @ViewBuilder
    private var sessionLine: some View {
        if let session = book.activeSession {
            RunningSessionLabel(session: session)
        } else if let session = book.lastFinishedSession {
            Text(LibraryShelf.lastReadLine(for: session))
        }
    }
}

/// "Reading now" with a live clock, or the time so far when the session is paused.
struct RunningSessionLabel: View {
    let session: ReadingSession

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: session.isPaused ? "pause.circle.fill" : "record.circle")
                .symbolRenderingMode(.hierarchical)
                .symbolEffect(.pulse, isActive: !session.isPaused)
                .accessibilityHidden(true)
            if let resumedAt = session.resumedAt {
                // The system draws the clock, so it stays right after the app was in the background.
                Text("Reading now, \(Text(resumedAt.addingTimeInterval(-session.accumulatedSeconds), style: .timer))")
                    .monospacedDigit()
            } else {
                Text("Paused after \(LibraryShelf.readingTime(session.duration()))")
            }
        }
        .fontWeight(.semibold)
        .foregroundStyle(.tint)
    }
}
