import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
final class FakeHost: NavigatorHost {
    var showMainWindowCalls = 0
    var terminateReplies: [Bool] = []
    func showMainWindow() { showMainWindowCalls += 1 }
    func replyToTerminate(_ shouldQuit: Bool) { terminateReplies.append(shouldQuit) }
}

@MainActor
@Suite struct NavigatorTests {
    let container: ModelContainer
    let library: Library
    let navigator: Navigator
    let host = FakeHost()
    let book: Book
    let other: Book

    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-12-10 12:00 UTC.
    static let today = Date(timeIntervalSince1970: 1_796_904_000)

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
        navigator = Navigator(library: library, today: { Self.today }, calendar: Self.utc)
        navigator.host = host
        book = try library.addBook(.manual(title: "Project Hail Mary", author: "Andy Weir", pageCount: 320),
                                   unit: .page, chapterCount: nil, cover: nil)
        other = try library.addBook(.manual(title: "Dune", author: "Frank Herbert", pageCount: 600),
                                    unit: .page, chapterCount: nil, cover: nil)
    }

    /// Selects a new session entry on `book`, with this body.
    private func openEntry(_ body: String = "", on target: Book? = nil) throws -> Entry {
        let entry = try library.startEntry(for: target ?? book)
        entry.body = body
        navigator.select(.entry(entry.id))
        return entry
    }

    private func entryCount() throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<Entry>())
    }

    // MARK: Navigating

    @Test func navigateChangesTheSelectionFromNonEntries() {
        navigator.navigate(to: .book(book.id))
        #expect(navigator.selection == .book(book.id))
        navigator.navigate(to: .add(query: "dune"))
        #expect(navigator.selection == .add(query: "dune"))
        #expect(navigator.previousSelection == .book(book.id))
        navigator.navigate(to: .none)
        #expect(navigator.selection == .none)
    }

    @Test func anotherAddKeepsTheFirstPreviousSelection() {
        navigator.navigate(to: .book(book.id))
        navigator.navigate(to: .add(query: "a"))
        navigator.navigate(to: .add(query: "b"))
        #expect(navigator.previousSelection == .book(book.id))
    }

    @Test func navigatingToTheCurrentDestinationDoesNothing() throws {
        let entry = try openEntry("Text with no progress.")
        navigator.navigate(to: .entry(entry.id))
        #expect(navigator.pendingExit == nil)
        #expect(host.showMainWindowCalls == 0)
    }

    @Test func aBlankSessionIsDeletedOnLeaving() throws {
        _ = try openEntry()
        navigator.navigate(to: .book(other.id))
        #expect(try entryCount() == 0)
        #expect(navigator.selection == .book(other.id))
    }

    @Test func selectedBookAndEntry() throws {
        let entry = try openEntry("x")
        #expect(navigator.selectedEntry?.id == entry.id)
        #expect(navigator.selectedBook?.id == book.id)
    }

    // MARK: Blocking

    @Test func textWithNoProgressBlocks() throws {
        let entry = try openEntry("Rocky!")
        let result = navigator.requestExit(for: .navigate(.book(other.id)))
        #expect(result == .blocked)
        #expect(navigator.pendingExit?.entryID == entry.id)
        #expect(navigator.pendingExit?.decision == .askForProgress)
        #expect(host.showMainWindowCalls == 1)
        #expect(navigator.selection == .entry(entry.id))
    }

    @Test func aSecondRequestWhilePendingIsDropped() throws {
        _ = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.requestExit(for: .navigate(.none)) == .dropped)
        guard case .navigate(let destination)? = navigator.pendingExit?.reason else {
            Issue.record("expected the first reason"); return
        }
        #expect(destination == .book(other.id))
        #expect(host.showMainWindowCalls == 1)
    }

    @Test func aBlankEntryDeletedBeforeACommandLandsOnItsBook() throws {
        _ = try openEntry()
        navigator.requestExit(for: .command {})
        #expect(navigator.selection == .book(book.id))
    }

    @Test func deletedInTheSheetBeforeACommandLandsOnTheBook() throws {
        _ = try openEntry("Rocky!")
        navigator.requestExit(for: .command {})
        navigator.resolvePendingExit(.deleted)
        #expect(navigator.selection == .book(book.id))
    }

    @Test func aQuitWhileAnotherExitIsPendingIsDropped() throws {
        _ = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.requestExit(for: .quit) == .dropped)
        #expect(host.terminateReplies.isEmpty)
    }

    // MARK: Resolving

    @Test func savedStoresProgressThenNavigates() throws {
        let entry = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.resolvePendingExit(.saved(142, raisingTotal: false)) == nil)
        #expect(entry.progressValue == 142)
        #expect(navigator.selection == .book(other.id))
        #expect(navigator.pendingExit == nil)
    }

    @Test func savedOverTheTotalKeepsThePendingExit() throws {
        _ = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.resolvePendingExit(.saved(400, raisingTotal: false))
            == .progress(.overTotal(320, .page)))
        #expect(navigator.pendingExit != nil)
    }

    @Test func savedRaisingTheTotal() throws {
        _ = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.resolvePendingExit(.saved(400, raisingTotal: true)) == nil)
        #expect(book.pageCount == 400)
        #expect(navigator.selection == .book(other.id))
    }

    @Test func deletedRemovesTheEntryThenNavigates() throws {
        _ = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.resolvePendingExit(.deleted) == nil)
        #expect(try entryCount() == 0)
        #expect(navigator.selection == .book(other.id))
    }

    @Test func cancelledStaysOnTheEntry() throws {
        let entry = try openEntry("Rocky!")
        navigator.navigate(to: .book(other.id))
        #expect(navigator.resolvePendingExit(.cancelled) == nil)
        #expect(navigator.selection == .entry(entry.id))
        #expect(entry.body == "Rocky!")
        #expect(entry.progressValue == nil)
        #expect(navigator.pendingExit == nil)
    }

    // MARK: Commands

    private func finishCommand() -> ExitReason {
        let library = self.library
        let id = book.id
        return .command { if let book = try? library.book(id: id) { _ = try? library.finish(book) } }
    }

    @Test func aCommandWaitsWhileBlocked() throws {
        _ = try openEntry("Rocky!")
        #expect(navigator.requestExit(for: finishCommand()) == .blocked)
        #expect(book.openReading != nil)
    }

    @Test func aCommandRunsAfterSaved() throws {
        _ = try openEntry("Rocky!")
        navigator.requestExit(for: finishCommand())
        navigator.resolvePendingExit(.saved(142, raisingTotal: false))
        #expect(book.openReading == nil)
    }

    @Test func aCommandNeverRunsAfterCancelled() throws {
        _ = try openEntry("Rocky!")
        navigator.requestExit(for: finishCommand())
        navigator.resolvePendingExit(.cancelled)
        #expect(book.openReading != nil)
    }

    // MARK: Quitting

    @Test func anAllowedQuitDoesNotReply() {
        #expect(navigator.requestExit(for: .quit) == .allowed)
        #expect(host.terminateReplies.isEmpty)
    }

    @Test func aBlockedQuitThenSavedQuits() throws {
        _ = try openEntry("Rocky!")
        #expect(navigator.requestExit(for: .quit) == .blocked)
        navigator.resolvePendingExit(.saved(10, raisingTotal: false))
        #expect(host.terminateReplies == [true])
    }

    @Test func aBlockedQuitThenCancelledStays() throws {
        _ = try openEntry("Rocky!")
        navigator.requestExit(for: .quit)
        navigator.resolvePendingExit(.cancelled)
        #expect(host.terminateReplies == [false])
    }

    // MARK: select and newEntry

    @Test func selectAfterTheEntryIsDeleted() throws {
        let entry = try openEntry("Rocky!")
        try library.delete(entry)
        navigator.select(.book(book.id))
        #expect(navigator.selection == .book(book.id))
        #expect(navigator.pendingExit == nil)
    }

    @Test func newEntryOnAFinishedBookSetsLastError() throws {
        try library.finish(book)
        navigator.newEntry(in: book)
        #expect(navigator.lastError == .noOpenReading)
    }

    @Test func newEntrySelectsTheNewEntry() throws {
        navigator.select(.book(book.id))
        navigator.newEntry(in: book)
        guard case .entry(let id) = navigator.selection else { Issue.record("expected an entry"); return }
        #expect(try library.entry(id: id)?.book?.id == book.id)
    }

    @Test func lastErrorIsClearedWhenTheSelectionChanges() throws {
        try library.finish(book)
        navigator.newEntry(in: book)
        navigator.navigate(to: .book(other.id))
        #expect(navigator.lastError == nil)
    }

    // MARK: Comics (C15)

    private func item(_ id: Int, _ label: String, _ day: String) -> IssueList.Item {
        IssueList.Item(metronID: id, label: label, coverURL: nil, coverDay: nil, storeDay: day)
    }

    private func series(next day: String) throws -> Book {
        let list = IssueList(items: [item(1015, "15", "2026-11-01"), item(1016, "16", day)])
        let candidate = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                        publisher: nil, issueCount: nil)
        return try library.addSeries(candidate, writers: "", issues: list, cover: nil)
    }

    @Test func askForIssueBlocksAndKeepsTheDecision() throws {
        let series = try series(next: "2026-12-01")
        _ = try openEntry("Great issue.", on: series)
        #expect(navigator.requestExit(for: .navigate(.book(other.id))) == .blocked)
        #expect(navigator.pendingExit?.decision == .askForIssue(suggested: "15"))
        #expect(host.showMainWindowCalls == 1)
    }

    @Test func savedIssueSavesAndNavigatesWithNoNotice() throws {
        let series = try series(next: "2026-12-01")
        let entry = try openEntry("Great issue.", on: series)
        navigator.navigate(to: .book(other.id))
        #expect(navigator.resolvePendingExit(.savedIssue("#15")) == nil)
        #expect(entry.progressLabel == "15")
        #expect(navigator.selection == .book(other.id))
        #expect(navigator.notice == nil)
    }

    @Test func didSaveIssueWithTheNextOneOut() throws {
        let series = try series(next: "2026-12-01")
        let entry = try openEntry("x", on: series)
        try library.setIssue("15", on: entry)
        navigator.didSaveIssue(on: series)
        #expect(navigator.notice == .askToStart(series.issues!.items[1]))
    }

    @Test func didSaveIssueWithTheNextOneLater() throws {
        let series = try series(next: "2026-12-24")
        let entry = try openEntry("x", on: series)
        try library.setIssue("15", on: entry)
        navigator.didSaveIssue(on: series)
        #expect(navigator.notice == .comesOut(series.issues!.items[1], day: "2026-12-24"))
        navigator.dismissNotice()
        #expect(navigator.notice == nil)
    }

    @Test func theNoticeClearsWhenTheEntryChanges() throws {
        let series = try series(next: "2026-12-01")
        let entry = try openEntry("x", on: series)
        try library.setIssue("15", on: entry)
        navigator.didSaveIssue(on: series)
        navigator.navigate(to: .book(other.id))
        #expect(navigator.notice == nil)
    }

    @Test func startNextIssueWaitsForTheGuard() throws {
        let series = try series(next: "2026-12-01")
        let entry = try openEntry("x", on: series)
        try library.setIssue("15", on: entry)
        let blocking = try openEntry("No issue yet.", on: series)
        navigator.startNextIssue()
        #expect(navigator.selection == .entry(blocking.id))
        #expect(navigator.pendingExit != nil)

        navigator.resolvePendingExit(.savedIssue("15"))
        guard case .entry(let id) = navigator.selection else { Issue.record("expected an entry"); return }
        #expect(id != blocking.id)
        #expect(try library.entry(id: id)?.book?.id == series.id)
    }

    // MARK: Adding and scanning

    @Test func openScannerWaitsForTheExitGuard() throws {
        _ = try openEntry("Rocky!")
        navigator.openScanner()
        #expect(navigator.pendingExit != nil)
        #expect(navigator.scannerOpen == false)
        #expect(navigator.resolvePendingExit(.saved(10, raisingTotal: false)) == nil)
        #expect(navigator.selection == .add(query: ""))
        #expect(navigator.scannerOpen == true)
    }

    @Test func openScannerFromNothingOpensRightAway() {
        navigator.openScanner()
        #expect(navigator.scannerOpen == true)
        #expect(navigator.selection == .add(query: ""))
        navigator.closeScanner()
        #expect(navigator.scannerOpen == false)
    }

    @Test func openAddShowsAnEmptyAddScreen() {
        navigator.select(.book(book.id))
        navigator.openAdd()
        #expect(navigator.selection == .add(query: ""))
        #expect(navigator.previousSelection == .book(book.id))
    }

    @Test func aPendingIssueIsTakenOnce() {
        let issue = IssueCandidate(
            metronID: 152001, label: "1",
            series: SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                    publisher: nil, issueCount: nil),
            coverURL: nil, writers: "", coverDay: nil, storeDay: nil)
        navigator.add(issue: issue, query: "76194138584600111")
        #expect(navigator.selection == .add(query: "76194138584600111"))
        #expect(navigator.takePendingIssue(for: "76194138584600111") == issue)
        #expect(navigator.takePendingIssue(for: "76194138584600111") == nil)
    }

    @Test func aPendingIssueOnlyGoesToItsOwnSearch() {
        let issue = IssueCandidate(
            metronID: 152001, label: "1",
            series: SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                    publisher: nil, issueCount: nil),
            coverURL: nil, writers: "", coverDay: nil, storeDay: nil)
        navigator.add(issue: issue, query: "76194138584600111")
        navigator.openAdd()
        #expect(navigator.takePendingIssue(for: "") == nil)
        #expect(navigator.takePendingIssue(for: "76194138584600111") == nil)
    }

    @Test func aScannedISBNIsRememberedForItsOwnSearch() {
        navigator.addScanned("9780441007462")
        #expect(navigator.selection == .add(query: "9780441007462"))
        #expect(navigator.takeScanned(for: "9780441007462"))
        #expect(!navigator.takeScanned(for: "9780441007462"))
        navigator.addScanned("9780441007462")
        #expect(!navigator.takeScanned(for: "dune"))
    }
}
