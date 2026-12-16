#if DEBUG
import Foundation
import SwiftData

/// Sample data for Xcode previews only. Never shown in the running app.
enum PreviewData {
    static func container() -> ModelContainer {
        let container = try! ModelContainer(
            for: Book.self, ReadingSession.self, SessionNote.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext

        let dune = Book(
            openLibraryKey: "/works/OL893415W", title: "Dune", authors: ["Frank Herbert"],
            firstPublishYear: 1965, coverID: 11481354, pageCount: 658
        )
        let rings = Book(
            openLibraryKey: "/works/OL27448W", title: "The Lord of the Rings",
            authors: ["J.R.R. Tolkien"], firstPublishYear: 1954, status: .finished
        )
        context.insert(dune)
        context.insert(rings)

        let start = Date.now.addingTimeInterval(-86_400)
        let session = ReadingSession(book: dune, startedAt: start, startPage: 212)
        context.insert(session)
        session.end(at: start.addingTimeInterval(24 * 60), endPage: 231)

        context.insert(SessionNote(
            session: session,
            title: "Seeing the future makes Paul less free",
            points: ["You felt unexpected sympathy for the Harkonnen side."],
            transcript: "I didn't expect to feel bad for the Harkonnen side.",
            createdAt: start.addingTimeInterval(25 * 60)
        ))
        return container
    }
}
#endif
