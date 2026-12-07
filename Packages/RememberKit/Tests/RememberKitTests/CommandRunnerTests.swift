import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
final class FakePanel: CommandRunnerHost {
    var hidden = 0
    var shown = 0
    var calls: [String] = []
    func hidePanel() { hidden += 1; calls.append("hide") }
    func showMainWindow() { shown += 1; calls.append("show") }
}

/// What each command does (entry 45, comics C26).
@MainActor
@Suite struct CommandRunnerTests {
    let container: ModelContainer
    let library: Library
    let navigator: Navigator
    let host = FakeHost()
    let panel = FakePanel()
    let runner: CommandRunner
    let dune: Book

    /// 2026-12-10 12:00 UTC.
    static let today = Date(timeIntervalSince1970: 1_796_904_000)

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
        navigator = Navigator(library: library, today: { Self.today }, calendar: NavigatorTests.utc)
        navigator.host = host
        runner = CommandRunner(navigator: navigator, host: panel, today: { Self.today },
                               calendar: NavigatorTests.utc)
        dune = try library.addBook(.manual(title: "Dune", author: "Frank Herbert", pageCount: 600),
                                   unit: .page, chapterCount: nil, cover: nil)
    }

    private func series(_ list: IssueList?) throws -> Book {
        let candidate = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                        publisher: "DC Comics", issueCount: 16)
        return try library.addSeries(candidate, writers: "", issues: list, cover: nil)
    }

    private func list(nextDay: String?) -> IssueList {
        IssueList(items: [
            .init(metronID: 1, label: "1", coverURL: nil, coverDay: nil, storeDay: "2026-10-01"),
            .init(metronID: 2, label: "2", coverURL: nil, coverDay: nil, storeDay: nextDay),
        ])
    }

    /// A typed entry with no stopping point, selected: leaving it asks.
    private func openTypedEntry(in book: Book) throws -> Entry {
        let entry = try library.startEntry(for: book)
        entry.body = "Paul meets the Fremen."
        navigator.select(.entry(entry.id))
        return entry
    }

    private var closedAndShown: Bool { panel.hidden == 1 && panel.shown == 1 }

    // MARK: The verbs that open the window

    @Test func addOpensTheAddScreen() {
        #expect(runner.run(.add, query: "gideon", book: nil, location: nil) == .close)
        #expect(navigator.selection == .add(query: "gideon"))
        #expect(closedAndShown)
    }

    /// The panel has focus, so showing the window first lets the app come
    /// to the front.
    @Test func theWindowShowsBeforeTheBarHides() throws {
        runner.run(.write, query: "dune", book: dune, location: nil)
        #expect(panel.calls == ["show", "hide"])
    }

    @Test func writeStartsASessionEntry() throws {
        #expect(runner.run(.write, query: "dune", book: dune, location: nil) == .close)
        let entry = try #require(navigator.selectedEntry)
        #expect(entry.kindValue == .session)
        #expect(entry.book?.id == dune.id)
        #expect(closedAndShown)
    }

    @Test func rememberOpensTheNewestEntryNotAMark() throws {
        let older = try library.startEntry(for: dune)
        older.body = "one"
        let newer = try library.startEntry(for: dune)
        newer.body = "two"
        newer.createdAt = older.createdAt.addingTimeInterval(60)
        let mark = try library.addMark(on: dune, value: 100, label: nil)
        mark.createdAt = older.createdAt.addingTimeInterval(120)

        #expect(runner.run(.remember, query: "dune", book: dune, location: nil) == .close)
        #expect(navigator.selection == .entry(newer.id))
    }

    @Test func rememberWithNoEntriesOpensTheOverview() {
        runner.run(.remember, query: "dune", book: dune, location: nil)
        #expect(navigator.selection == .book(dune.id))
    }

    @Test func finishOpensTheReview() throws {
        runner.run(.finish, query: "dune", book: dune, location: nil)
        let review = try #require(navigator.selectedEntry)
        #expect(review.kindValue == .review)
        #expect(!dune.isCurrent)
    }

    @Test func finishWaitsForTheSheet() throws {
        _ = try openTypedEntry(in: dune)
        #expect(runner.run(.finish, query: "dune", book: dune, location: nil) == .close)
        #expect(navigator.pendingExit != nil)
        #expect(dune.isCurrent)

        navigator.resolvePendingExit(.saved(142, raisingTotal: false))
        #expect(!dune.isCurrent)
        #expect(navigator.selectedEntry?.kindValue == .review)
    }

    @Test func anErrorGoesToLastError() throws {
        try library.finish(dune)
        navigator.select(.none)
        runner.run(.write, query: "dune", book: dune, location: nil)
        #expect(navigator.lastError == .noOpenReading)
    }

    // MARK: mark

    private var marks: [Entry] { dune.allEntriesByDate.filter(\.isMark) }

    @Test func markOnABookStaysInTheBar() {
        #expect(runner.run(.mark, query: "dune 142", book: dune, location: "142") == .message("Marked page 142"))
        #expect(marks.map(\.progressValue) == [142])
        #expect(panel.hidden == 0 && panel.shown == 0)
        #expect(host.showMainWindowCalls == 0)
    }

    @Test func markOnABookWithNoPageHints() {
        #expect(runner.run(.mark, query: "dune", book: dune, location: nil)
            == .hint("type the page: mark dune 142"))
        #expect(marks.isEmpty)
    }

    @Test func markOnAChapterBookHintsTheChapter() throws {
        let book = try library.addBook(.manual(title: "Piranesi", author: "", pageCount: nil),
                                       unit: .chapter, chapterCount: 20, cover: nil)
        #expect(runner.run(.mark, query: "pir", book: book, location: nil)
            == .hint("type the chapter: mark pir 12"))
    }

    @Test func markErrorsShowInTheBar() {
        let outcome = runner.run(.mark, query: "dune 900", book: dune, location: "900")
        #expect(outcome == .message(LibraryError.progress(.overTotal(600, .page)).errorDescription!))
        #expect(marks.isEmpty)
    }

    @Test func markOnASeriesSaysWhatsNext() throws {
        let batman = try series(list(nextDay: "2026-12-24"))
        #expect(runner.run(.mark, query: "batman", book: batman, location: nil)
            == .message("Marked #1 · #2 comes out Dec 24"))
    }

    @Test func markOnASeriesNextIssueLines() throws {
        let out = try series(list(nextDay: "2026-12-01"))
        #expect(runner.run(.mark, query: "b", book: out, location: "1") == .message("Marked #1 · #2 is out"))

        let noDate = try series(list(nextDay: nil))
        #expect(runner.run(.mark, query: "b", book: noDate, location: "1") == .message("Marked #1 · #2 has no date yet"))
        #expect(runner.run(.mark, query: "b", book: noDate, location: "2") == .message("Marked #2"))
    }

    @Test func markOnASeriesWithNothingNextHints() throws {
        let batman = try series(nil)
        #expect(runner.run(.mark, query: "batman", book: batman, location: nil)
            == .hint("type the issue: mark batman #15"))
    }

    @Test func markWaitsForTheSheetThenSaves() throws {
        _ = try openTypedEntry(in: dune)
        #expect(runner.run(.mark, query: "dune 150", book: dune, location: "150") == .close)
        #expect(host.showMainWindowCalls == 1)
        #expect(marks.isEmpty)

        navigator.resolvePendingExit(.saved(142, raisingTotal: false))
        #expect(marks.map(\.progressValue) == [150])
    }

    @Test func aDeferredMarkErrorGoesToLastError() throws {
        _ = try openTypedEntry(in: dune)
        runner.run(.mark, query: "dune 900", book: dune, location: "900")
        navigator.resolvePendingExit(.saved(142, raisingTotal: false))
        #expect(navigator.lastError == .progress(.overTotal(600, .page)))
    }

    @Test func markWhileASheetIsUpShowsTheWindow() throws {
        _ = try openTypedEntry(in: dune)
        navigator.requestExit(for: .navigate(.none))
        #expect(runner.run(.mark, query: "dune 150", book: dune, location: "150") == .close)
        #expect(closedAndShown)
        #expect(marks.isEmpty)
    }
}
