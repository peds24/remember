import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct EntryExitGuardTests {
    let container: ModelContainer
    let library: Library
    let book: Book

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
        book = try library.addBook(.manual(title: "Dune", author: "Frank Herbert", pageCount: 600),
                                   unit: .page, chapterCount: nil, cover: nil)
    }

    private func series() throws -> Book {
        let list = IssueList(items: [
            IssueList.Item(metronID: 1015, label: "15", coverURL: nil, coverDay: nil, storeDay: "2026-11-01"),
            IssueList.Item(metronID: 1016, label: "16", coverURL: nil, coverDay: nil, storeDay: "2026-12-01"),
        ])
        let candidate = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                        publisher: nil, issueCount: nil)
        return try library.addSeries(candidate, writers: "", issues: list, cover: nil)
    }

    @Test func reviewLeaves() throws {
        let review = try library.finish(book)
        review.body = "Loved it."
        #expect(EntryExitGuard.decide(for: review) == .leave)
    }

    @Test func unknownKindLeaves() throws {
        let entry = try library.startEntry(for: book)
        entry.kind = "sketch"
        #expect(EntryExitGuard.decide(for: entry) == .leave)
    }

    @Test func sessionWithProgressLeaves() throws {
        let entry = try library.startEntry(for: book)
        try library.setProgress(42, on: entry)
        #expect(EntryExitGuard.decide(for: entry) == .leave)
    }

    @Test func blankSessionIsDeleted() throws {
        let entry = try library.startEntry(for: book)
        entry.body = "  \n "
        #expect(EntryExitGuard.decide(for: entry) == .deleteThenLeave)
    }

    @Test func sessionWithTextAsksForProgress() throws {
        let entry = try library.startEntry(for: book)
        entry.body = "Paul meets the Fremen."
        #expect(EntryExitGuard.decide(for: entry) == .askForProgress)
    }

    @Test func markLeaves() throws {
        let mark = try library.addMark(on: book, value: 100, label: nil)
        #expect(EntryExitGuard.decide(for: mark) == .leave)
    }

    @Test func seriesSessionWithTextAsksForTheIssue() throws {
        let series = try series()
        try library.addMark(on: series, value: nil, label: "15")
        let entry = try library.startEntry(for: series)
        entry.body = "Wild issue."
        #expect(EntryExitGuard.decide(for: entry) == .askForIssue(suggested: "16"))
    }

    @Test func blankSeriesSessionIsDeleted() throws {
        let entry = try library.startEntry(for: try series())
        #expect(EntryExitGuard.decide(for: entry) == .deleteThenLeave)
    }
}
