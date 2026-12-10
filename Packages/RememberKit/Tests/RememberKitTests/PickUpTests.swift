import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct PickUpTests {
    let container: ModelContainer
    let library: Library

    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-12-10 12:00 UTC, a Thursday.
    static let today = Date(timeIntervalSince1970: 1_796_904_000)

    static func daysAgo(_ days: Int) -> Date { today.addingTimeInterval(-Double(days) * 86_400) }
    static func day(_ offset: Int) -> String { IssueList.day(today.addingTimeInterval(Double(offset) * 86_400), calendar: utc) }

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    private func cards() throws -> [PickUp.Card] {
        let books = try container.mainContext.fetch(FetchDescriptor<Book>())
        return PickUp.cards(for: books, today: Self.today, calendar: Self.utc)
    }

    private func book(_ title: String = "Dune") throws -> Book {
        try library.addBook(.manual(title: title, author: "", pageCount: 617), unit: .page, chapterCount: nil, cover: nil)
    }

    private func entry(_ body: String, page: Int?, daysAgo: Int, on book: Book) throws {
        let entry = try library.startEntry(for: book)
        entry.body = body
        if let page { try library.setProgress(page, on: entry) }
        entry.createdAt = Self.daysAgo(daysAgo)
    }

    private func series(at stop: String, next: String?) throws -> Book {
        var items = (1...15).map {
            IssueList.Item(metronID: $0, label: "\($0)", coverURL: nil, coverDay: nil, storeDay: Self.day(-200 + $0))
        }
        items.append(IssueList.Item(metronID: 16, label: "16", coverURL: nil, coverDay: nil, storeDay: next))
        let book = try library.addSeries(
            SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024, publisher: nil, issueCount: nil),
            writers: "", issues: IssueList(items: items), cover: nil)
        let mark = try library.addMark(on: book, value: nil, label: stop)
        mark.createdAt = Self.daysAgo(2)
        return book
    }

    // MARK: Books

    @Test func aBookWithEntries() throws {
        let dune = try book()
        try entry("Paul and Jessica make it to the sietch.", page: 212, daysAgo: 2, on: dune)
        let card = try #require(try cards().first)
        #expect(card.title == "Dune")
        #expect(card.lastLine == "Paul and Jessica make it to the sietch.")
        #expect(card.whereAndWhen == "p. 212 · Tuesday")
        #expect(card.action == .continueReading)
        #expect(card.pill == nil)
    }

    @Test func aNewerMarkSetsWhereButNotTheLine() throws {
        let dune = try book()
        try entry("The water discipline scene.", page: 200, daysAgo: 3, on: dune)
        let mark = try library.addMark(on: dune, value: 230, label: nil)
        mark.createdAt = Self.today
        let card = try #require(try cards().first)
        #expect(card.lastLine == "The water discipline scene.")
        #expect(card.whereAndWhen == "Read p. 230 · today")
    }

    @Test func aNewBook() throws {
        _ = try book()
        let card = try #require(try cards().first)
        #expect(card.lastLine == nil)
        #expect(card.whereAndWhen == nil)
        #expect(card.action == .start)
    }

    @Test func anEmptyEntryHasNoLine() throws {
        let dune = try book()
        try entry("", page: nil, daysAgo: 1, on: dune)
        let card = try #require(try cards().first)
        #expect(card.lastLine == nil)
        #expect(card.action == .continueReading)
    }

    /// "Where did you stop?" can save an entry with no text, just a page.
    /// The card still shows my last real line.
    @Test func aBlankNewerEntryKeepsTheOlderLine() throws {
        let dune = try book()
        try entry("The water discipline scene.", page: 200, daysAgo: 3, on: dune)
        try entry("", page: 230, daysAgo: 0, on: dune)
        let card = try #require(try cards().first)
        #expect(card.lastLine == "The water discipline scene.")
        #expect(card.whereAndWhen == "p. 230 · today")
    }

    // MARK: Series

    @Test func aSeriesWithTheNextIssueOut() throws {
        _ = try series(at: "15", next: Self.day(-1))
        let card = try #require(try cards().first)
        #expect(card.isComic)
        #expect(card.pill == "#16 is out")
        #expect(card.action == .readNext("16"))
        #expect(card.whereAndWhen == "Read #15 · Tuesday")
    }

    @Test func aSeriesWithTheNextIssueSoon() throws {
        _ = try series(at: "15", next: Self.day(3))
        let card = try #require(try cards().first)
        #expect(card.pill == "#16 comes out Sunday")
        #expect(card.action == .continueReading)
    }

    @Test func aSeriesWithTheNextIssueLater() throws {
        _ = try series(at: "15", next: Self.day(30))
        #expect(try cards().first?.pill == nil)
    }

    @Test func aSeriesWithNoListHasNoPill() throws {
        _ = try library.addSeries(
            SeriesCandidate(metronID: 7701, name: "Saga", startYear: nil, publisher: nil, issueCount: nil),
            writers: "", issues: nil, cover: nil)
        let card = try #require(try cards().first)
        #expect(card.pill == nil)
        #expect(card.action == .start)
    }

    // MARK: The list

    @Test func cardsComeMostRecentFirst() throws {
        let dune = try book("Dune")
        let neuro = try book("Neuromancer")
        try entry("Older.", page: 10, daysAgo: 5, on: dune)
        try entry("Newer.", page: 10, daysAgo: 1, on: neuro)
        #expect(try cards().map(\.title) == ["Neuromancer", "Dune"])
    }

    @Test func finishedBooksAreLeftOut() throws {
        let dune = try book("Dune")
        _ = try book("Neuromancer")
        _ = try library.finish(dune)
        #expect(try cards().map(\.title) == ["Neuromancer"])
    }

    @Test func relativeDays() {
        func day(_ n: Int) -> String { PickUp.relativeDay(Self.daysAgo(n), today: Self.today, calendar: Self.utc) }
        #expect(day(0) == "today")
        #expect(day(1) == "yesterday")
        #expect(day(3) == "Monday")
        #expect(day(8) == "Dec 2")
    }

    @Test func aFutureDayIsToday() {
        #expect(PickUp.relativeDay(Self.daysAgo(-2), today: Self.today, calendar: Self.utc) == "today")
    }

    @Test func anOlderYearShowsTheYear() {
        #expect(PickUp.relativeDay(Self.daysAgo(400), today: Self.today, calendar: Self.utc) == "Nov 5, 2025")
    }
}
