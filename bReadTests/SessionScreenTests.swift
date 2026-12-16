import Foundation
import SwiftData
import Testing
@testable import bRead

@MainActor
struct SessionLogTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private let context: ModelContext

    init() throws {
        context = ModelContext(try ModelContainer(
            for: Book.self, ReadingSession.self, SessionNote.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        ))
    }

    private func makeBook(_ title: String, currentPage: Int? = nil) -> Book {
        let book = Book(openLibraryKey: "/works/\(title)", title: title, authors: [])
        book.currentPage = currentPage
        context.insert(book)
        return book
    }

    @Test func startsAtTheCurrentPageAndSavesAtOnce() throws {
        let session = try SessionLog.open(makeBook("Dune", currentPage: 212), in: context, at: start)
        #expect(session.startPage == 212)
        #expect(!session.isPaused)
        #expect(!context.hasChanges)
        // A second context only sees what reached the store.
        #expect(try ModelContext(context.container).fetchCount(FetchDescriptor<ReadingSession>()) == 1)
    }

    @Test func reopeningResumesTheActiveSession() throws {
        let book = makeBook("Dune")
        let first = try SessionLog.open(book, in: context, at: start)
        let again = try SessionLog.open(book, in: context, at: start.addingTimeInterval(600))
        #expect(again.id == first.id)
        #expect(again.duration(at: start.addingTimeInterval(600)) == 600)
        #expect(book.sessions.count == 1)
    }

    @Test func reopeningAPausedSessionKeepsItPaused() throws {
        let book = makeBook("Dune")
        try SessionLog.open(book, in: context, at: start).pause(at: start.addingTimeInterval(60))
        let again = try SessionLog.open(book, in: context, at: start.addingTimeInterval(600))
        #expect(again.isPaused)
        #expect(again.duration(at: start.addingTimeInterval(600)) == 60)
    }

    @Test func anEndedSessionIsNotResumed() throws {
        let book = makeBook("Dune")
        let first = try SessionLog.open(book, in: context, at: start)
        first.end(at: start.addingTimeInterval(60), endPage: 30)
        let second = try SessionLog.open(book, in: context, at: start.addingTimeInterval(600))
        #expect(second.id != first.id)
        #expect(second.startPage == 30)
    }

    @Test func onlyOneBookIsTimedAtOnce() throws {
        let dune = try SessionLog.open(makeBook("Dune"), in: context, at: start)
        let emma = try SessionLog.open(makeBook("Emma"), in: context, at: start.addingTimeInterval(60))
        #expect(dune.isPaused)
        #expect(dune.isActive)
        #expect(dune.duration(at: start.addingTimeInterval(999)) == 60)

        try SessionLog.resume(dune, in: context, at: start.addingTimeInterval(100))
        #expect(!dune.isPaused)
        #expect(emma.isPaused)
    }

    @Test func discardingLeavesTheBookAlone() throws {
        let book = makeBook("Dune", currentPage: 212)
        let session = try SessionLog.open(book, in: context, at: start)
        session.endPage = 300
        try SessionLog.discard(session, in: context)
        #expect(try context.fetchCount(FetchDescriptor<ReadingSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Book>()) == 1)
        #expect(book.currentPage == 212)
    }

    @Test func clockAddsHoursOnlyWhenNeeded() {
        #expect(SessionTimer.clock(0) == "00:00")
        #expect(SessionTimer.clock(1453) == "24:13")
        #expect(SessionTimer.clock(3600) == "1:00:00")
        #expect(SessionTimer.wholeSeconds(59.9999) == 60)
        #expect(SessionTimer.wholeSeconds(59.5) == 59)
    }
}

struct PageNumberTests {
    @Test(arguments: [
        ("231", 231), ("0231", 231), (" 23 1", 231), ("٢٣١", 231), ("1234567", 12345),
        ("", nil), ("0", nil), ("abc", nil),
    ] as [(String, Int?)])
    func parsesTypedPages(input: String, expected: Int?) {
        #expect(PageNumber.parse(input) == expected)
    }

    @Test func warnsOutsideTheBookButNotAtItsEdges() {
        func check(_ page: Int) -> PageNumber.Warning? {
            PageNumber.warning(for: page, startPage: 212, pageCount: 658)
        }
        #expect(check(211) == .beforeStart(212))
        #expect(check(212) == nil)
        #expect(check(658) == nil)
        #expect(check(659) == .pastEnd(658))
        #expect(PageNumber.warning(for: 9999, startPage: nil, pageCount: nil) == nil)
        #expect(PageNumber.warning(for: 5, startPage: nil, pageCount: 0) == nil)
    }

    private func candidates(_ texts: [String], start: Int? = 212, count: Int? = 658) -> [Int] {
        let lines = texts.enumerated().map { index, text in
            PageNumber.Line(text: text, y: (Double(index) + 0.5) / Double(texts.count))
        }
        return PageNumber.candidates(in: lines, startPage: start, pageCount: count)
    }

    @Test(arguments: ["231", "- 231 -", "— 231 —", "Page 231", "p. 231 of 658", "231 | Frank Herbert", "DUNE 231"])
    func readsCommonPageNumberStyles(text: String) {
        #expect(candidates([text]) == [231])
    }

    @Test(arguments: [
        "In 1965 he finished the book after years of work", "Chapter 12", "it cost 3.5", "1,234", "xiv", "B612", "",
    ])
    func ignoresOtherNumbers(text: String) {
        #expect(candidates([text]).isEmpty)
    }

    @Test func prefersAPageThatFitsTheBook() {
        // A chapter number at the top, a year on its own line and the real page number.
        #expect(candidates(["12", "some running text", "1965", "more running text", "231"]).first == 231)
    }

    @Test func facingPagesPickTheOneCloserToTheStart() {
        #expect(candidates(["233", "232"], start: 212) == [232, 233])
    }

    @Test func aPageOutsideTheBookIsStillOffered() {
        #expect(candidates(["700"]) == [700])
    }
}
