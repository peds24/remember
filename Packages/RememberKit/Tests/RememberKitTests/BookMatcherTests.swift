import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct BookMatcherTests {
    let container: ModelContainer
    let library: Library

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    /// A book added `minutesAgo` minutes before 2026-12-10.
    @discardableResult
    private func book(_ title: String, minutesAgo: Double = 0, pages: Int? = 300) throws -> Book {
        let book = try library.addBook(.manual(title: title, author: "", pageCount: pages),
                                       unit: .page, chapterCount: nil, cover: nil)
        book.addedAt = Date(timeIntervalSince1970: 1_796_904_000 - minutesAgo * 60)
        return book
    }

    @discardableResult
    private func series(_ name: String, year: Int? = nil, list: IssueList? = nil, minutesAgo: Double = 0) throws -> Book {
        let candidate = SeriesCandidate(metronID: Int.random(in: 1...999_999), name: name, startYear: year,
                                        publisher: nil, issueCount: nil)
        let book = try library.addSeries(candidate, writers: "", issues: list, cover: nil)
        book.addedAt = Date(timeIntervalSince1970: 1_796_904_000 - minutesAgo * 60)
        return book
    }

    private func titles(_ books: [Book]) -> [String] { books.map(\.title) }

    // MARK: match (v1-core)

    @Test func prefixBeforeContains() throws {
        try book("The Hamlet Fire", minutesAgo: 0)
        try book("Hamnet", minutesAgo: 10)
        #expect(titles(BookMatcher.match("ham", in: try library.allBooks())) == ["Hamnet", "The Hamlet Fire"])
    }

    @Test func ignoresAccents() throws {
        try book("Café")
        #expect(titles(BookMatcher.match("cafe", in: try library.allBooks())) == ["Café"])
    }

    @Test func newerActivityFirst() throws {
        try book("Dune Messiah", minutesAgo: 10)
        try book("Dune", minutesAgo: 0)
        #expect(titles(BookMatcher.match("dune", in: try library.allBooks())) == ["Dune", "Dune Messiah"])
    }

    @Test func atMostFive() throws {
        for i in 1...7 { try book("Book \(i)", minutesAgo: Double(i)) }
        #expect(BookMatcher.match("book", in: try library.allBooks()).count == 5)
    }

    @Test func emptyQueryIsTheFirstFiveByActivity() throws {
        for i in 1...7 { try book("Book \(i)", minutesAgo: Double(i)) }
        #expect(titles(BookMatcher.match("", in: try library.allBooks()))
            == ["Book 1", "Book 2", "Book 3", "Book 4", "Book 5"])
    }

    // MARK: matchMark (C16)

    private func marks(_ query: String) throws -> [(String, String?)] {
        BookMatcher.matchMark(query, in: try library.allBooks()).map { ($0.book.title, $0.location) }
    }

    @Test func seriesWithAnIssue() throws {
        try series("Absolute Batman", year: 2024)
        let found = try marks("batman #15")
        #expect(found.count == 1)
        #expect(found.first?.0 == "Absolute Batman")
        #expect(found.first?.1 == "15")
    }

    @Test func seriesWithAnAnnual() throws {
        try series("Absolute Batman", year: 2024)
        #expect(try marks("absolute batman #annual 1").first?.1 == "annual 1")
    }

    @Test func anExactSeriesTitleBeatsABookSplit() throws {
        try book("X-Men", minutesAgo: 0)
        try series("X-Men 97", year: 2024, minutesAgo: 10)
        let found = try marks("x-men 97")
        #expect(found.map(\.0) == ["X-Men 97", "X-Men"])
        #expect(found[0].1 == nil)
        #expect(found[1].1 == "97")
    }

    @Test func bookWithAPage() throws {
        try book("Dune")
        let found = try marks("dune 142")
        #expect(found.map(\.0) == ["Dune"])
        #expect(found.first?.1 == "142")
    }

    @Test func bookWithNoLocation() throws {
        try book("Dune")
        let found = try marks("dune")
        #expect(found.map(\.0) == ["Dune"])
        #expect(found.first?.1 == nil)
    }

    @Test func aNumberTitle() throws {
        try book("1984")
        let found = try marks("1984")
        #expect(found.map(\.0) == ["1984"])
        #expect(found.first?.1 == nil)
    }

    @Test func aHyphenatedNumberIsNotSplit() throws {
        try book("Catch-22")
        let found = try marks("catch-22")
        #expect(found.map(\.0) == ["Catch-22"])
        #expect(found.first?.1 == nil)
    }

    @Test func onlyCurrentReads() throws {
        let done = try book("Dune")
        try library.finish(done)
        #expect(try marks("dune 10").isEmpty)
    }

    @Test func suggestionText() throws {
        let list = IssueList(items: [
            IssueList.Item(metronID: 1, label: "15", coverURL: nil, coverDay: nil, storeDay: nil),
            IssueList.Item(metronID: 2, label: "16", coverURL: nil, coverDay: nil, storeDay: nil),
        ])
        let batman = try series("Absolute Batman", year: 2024, list: list)
        try library.addMark(on: batman, value: nil, label: "15")
        try book("Dune")

        #expect(BookMatcher.matchMark("batman", in: try library.allBooks()).first?.text
            == "Absolute Batman (2024) · #16")
        #expect(BookMatcher.matchMark("batman #20", in: try library.allBooks()).first?.text
            == "Absolute Batman (2024) · #20")
        #expect(BookMatcher.matchMark("dune 142", in: try library.allBooks()).first?.text
            == "Dune · page 142")
    }
}
