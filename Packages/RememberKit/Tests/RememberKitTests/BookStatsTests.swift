import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct BookStatsTests {
    let container: ModelContainer
    let library: Library
    let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    private func date(_ day: String, hour: Int = 12) -> Date {
        let parts = day.split(separator: "-").map { Int($0)! }
        return utc.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour))!
    }

    private func book(pages: Int? = 320, chapters: Int? = nil, unit: ProgressUnit = .page,
                      started: String = "2026-12-01") throws -> Book {
        let candidate = BookCandidate(title: "Project Hail Mary", author: "Andy Weir", isbn: nil,
                                      pageCount: pages, coverURL: nil, year: nil,
                                      source: .openLibrary, sourceID: nil)
        let book = try library.addBook(candidate, unit: unit, chapterCount: chapters, cover: nil)
        book.openReading?.startedAt = date(started, hour: 9)
        return book
    }

    /// Adds session entries with these stopping points, an hour apart.
    private func log(_ values: [Int], on book: Book, from day: String = "2026-12-01") throws {
        for (index, value) in values.enumerated() {
            let entry = try library.startEntry(for: book)
            entry.createdAt = date(day).addingTimeInterval(Double(index) * 3600)
            try library.setProgress(value, on: entry)
        }
    }

    private func stats(_ book: Book, reading: Reading? = nil, today: String) -> BookStats {
        BookStats.make(book: book, reading: reading ?? book.latestReading!, minutesPerPage: 1.5,
                       today: date(today), calendar: utc)
    }

    // MARK: Books (v1-core)

    @Test func noEntriesShowsOnlyTheDay() throws {
        let s = stats(try book(), today: "2026-12-01")
        #expect(s.position == nil)
        #expect(s.percentDone == nil)
        #expect(s.remaining == nil)
        #expect(s.dayNumber == 1)
        #expect(s.estimatedMinutes == nil)
        #expect(s.displayParts() == ["day 1"])
    }

    @Test func fullStats() throws {
        let book = try book()
        try log([0, 100, 80, 142], on: book)
        let s = stats(book, today: "2026-12-12")
        #expect(s.position == 142)
        #expect(s.percentDone == 44)
        #expect(s.remaining == 178)
        #expect(s.dayNumber == 12)
        #expect(s.estimatedMinutes == 243)
        #expect(s.displayString == "page 142 · 44% · 178 pages left · day 12 · ≈ 4 h 3 m read (estimate)")
    }

    @Test func noTotalHidesPercentAndRemaining() throws {
        let book = try book(pages: nil)
        try log([50], on: book)
        let s = stats(book, today: "2026-12-02")
        #expect(s.percentDone == nil)
        #expect(s.remaining == nil)
        #expect(s.position == 50)
    }

    @Test func chapterBookWithNoCount() throws {
        let book = try book(pages: nil, unit: .chapter)
        try log([7], on: book)
        #expect(stats(book, today: "2026-12-12").displayString == "chapter 7 · day 12")
    }

    @Test func anEndedReadingCountsToItsEnd() throws {
        let book = try book()
        try library.finish(book)
        book.latestReading?.endedAt = date("2026-12-12")
        #expect(stats(book, today: "2027-01-05").dayNumber == 12)
    }

    @Test func aRereadStartsFromZero() throws {
        let book = try book()
        try log([0, 200], on: book)
        try library.finish(book)
        let second = try library.readAgain(book)
        second.startedAt = date("2026-12-20", hour: 9)
        try log([0, 50], on: book, from: "2026-12-20")
        let s = stats(book, reading: second, today: "2026-12-20")
        #expect(s.position == 50)
        #expect(s.percentDone == 15)
        #expect(s.estimatedMinutes == 75)
        #expect(s.dayNumber == 1)
    }

    @Test func aLowerTotalClamps() throws {
        let book = try book()
        try log([142], on: book)
        book.pageCount = 100
        let s = stats(book, today: "2026-12-02")
        #expect(s.remaining == 0)
        #expect(s.percentDone == 100)
    }

    @Test func formatEstimate() {
        #expect(BookStats.formatEstimate(minutes: 35) == "≈ 35 m read (estimate)")
        #expect(BookStats.formatEstimate(minutes: 250) == "≈ 4 h 10 m read (estimate)")
        #expect(BookStats.formatEstimate(minutes: 240) == "≈ 4 h read (estimate)")
        #expect(BookStats.formatEstimate(minutes: 0) == nil)
    }

    @Test func readingPace() {
        #expect(ReadingPace.defaultMinutesPerPage == 1.5)
        #expect(ReadingPace.range == 0.5...5.0)
        #expect(ReadingPace.step == 0.1)
        #expect(ReadingPace.defaultsKey == "minutesPerPage")
    }

    // MARK: Comics (C14)

    private func item(_ id: Int, _ label: String, _ day: String) -> IssueList.Item {
        IssueList.Item(metronID: id, label: label, coverURL: nil, coverDay: nil, storeDay: day)
    }

    private func series(_ items: [IssueList.Item]) throws -> Book {
        let candidate = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                        publisher: nil, issueCount: nil)
        let book = try library.addSeries(candidate, writers: "", issues: IssueList(items: items), cover: nil)
        book.openReading?.startedAt = date("2026-10-01", hour: 9)
        return book
    }

    @Test func seriesShowsTheIssueAndHowManyAreOut() throws {
        let book = try series([item(1, "14", "2026-10-01"), item(2, "15", "2026-11-01"),
                               item(3, "16", "2026-11-15"), item(4, "17", "2026-11-29"),
                               item(5, "18", "2027-01-01")])
        try library.addMark(on: book, value: nil, label: "#15")
        let s = stats(book, today: "2026-11-30")
        #expect(s.issueLabel == "15")
        #expect(s.outSince == 2)
        #expect(s.percentDone == nil)
        #expect(s.remaining == nil)
        #expect(s.estimatedMinutes == nil)
        #expect(s.displayString == "#15 · 2 out since · day 61")
    }

    @Test func seriesCaughtUp() throws {
        let book = try series([item(1, "14", "2026-10-01"), item(2, "15", "2026-11-01"),
                               item(3, "16", "2027-01-01")])
        try library.addMark(on: book, value: nil, label: "15")
        #expect(stats(book, today: "2026-11-30").displayString == "#15 · day 61")
    }

    @Test func seriesWithNoStop() throws {
        let book = try series([item(1, "1", "2026-10-01")])
        #expect(stats(book, today: "2026-10-01").displayString == "day 1")
    }

    @Test func marksCountOnBooks() throws {
        let book = try book()
        try log([100], on: book)
        let mark = try library.addMark(on: book, value: 142, label: nil)
        mark.createdAt = date("2026-12-02")
        let s = stats(book, today: "2026-12-02")
        #expect(s.position == 142)
        #expect(s.percentDone == 44)
        #expect(s.estimatedMinutes == 213)
    }
}
