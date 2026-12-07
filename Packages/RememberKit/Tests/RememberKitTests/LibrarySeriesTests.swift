import Foundation
import SwiftData
import Testing
@testable import RememberKit

/// The comics additions to `Library` (comics C10, C11).
@MainActor
@Suite struct LibrarySeriesTests {
    let container: ModelContainer
    let library: Library

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    static func item(_ id: Int, _ label: String, _ day: String? = nil) -> IssueList.Item {
        IssueList.Item(metronID: id, label: label, coverURL: nil, coverDay: nil, storeDay: day)
    }

    /// #14, #15, #16 and Annual 1.
    static let list = IssueList(items: [
        item(1014, "14", "2026-10-01"),
        item(1015, "15", "2026-11-01"),
        item(1016, "16", "2026-12-01"),
        item(1099, "Annual 1", "2026-12-20"),
    ])

    private let batman = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                         publisher: "DC Comics", issueCount: 16)

    private func series(list: IssueList? = LibrarySeriesTests.list) throws -> Book {
        try library.addSeries(batman, writers: "Scott Snyder", issues: list, cover: nil)
    }

    private func book(_ title: String = "Project Hail Mary") throws -> Book {
        let candidate = BookCandidate(title: title, author: "Andy Weir", isbn: nil, pageCount: 320,
                                      coverURL: nil, year: nil, source: .openLibrary, sourceID: nil)
        return try library.addBook(candidate, unit: .page, chapterCount: nil, cover: nil)
    }

    private func stopLabel(_ book: Book) -> String? {
        book.openReading.flatMap { book.currentStop(in: $0)?.label }
    }

    // MARK: Adding

    @Test func addSeriesIsACurrentReadByIssue() throws {
        let book = try series()
        #expect(book.isSeries)
        #expect(book.unit == .issue)
        #expect(book.source == "metron")
        #expect(book.sourceID == "7700")
        #expect(book.author == "Scott Snyder")
        #expect(book.publisher == "DC Comics")
        #expect(book.startYear == 2024)
        #expect(book.issues == Self.list)
        #expect(book.issueListFetchedAt != nil)
        #expect(book.isCurrent)
    }

    @Test func addSeriesWithoutAListHasNoFetchDate() throws {
        let book = try series(list: nil)
        #expect(book.issueList == nil)
        #expect(book.issueListFetchedAt == nil)
    }

    @Test func addManualSeries() throws {
        let book = try library.addManualSeries(name: "Saga", publisher: "Image")
        #expect(book.isSeries)
        #expect(book.source == "manual")
        #expect(book.unit == .issue)
        #expect(book.publisher == "Image")
        #expect(book.isCurrent)
        #expect(throws: LibraryError.blankTitle) { try library.addManualSeries(name: "  ", publisher: nil) }
    }

    @Test func addBookTakesAFormat() throws {
        let candidate = BookCandidate(title: "Saga Vol. 1", author: "", isbn: nil, pageCount: 160,
                                      coverURL: nil, year: nil, source: .openLibrary, sourceID: nil)
        let book = try library.addBook(candidate, unit: .page, chapterCount: nil, cover: nil, format: .collected)
        #expect(book.formatValue == .collected)
    }

    @Test func setCoverIfMissingOnlyFillsABlank() throws {
        let book = try series()
        try library.setCoverIfMissing(Data([1]), on: book)
        try library.setCoverIfMissing(Data([2]), on: book)
        #expect(book.coverImage == Data([1]))
    }

    @Test func updateSeries() throws {
        let book = try series()
        try library.updateSeries(book, title: "Absolute Batman (2024)", publisher: nil)
        #expect(book.title == "Absolute Batman (2024)")
        #expect(book.publisher == nil)
        #expect(throws: LibraryError.blankTitle) { try library.updateSeries(book, title: " ", publisher: nil) }
    }

    // MARK: Marks and issues

    @Test func markByLabelTakesTheListsIDAndSpelling() throws {
        let book = try series()
        let mark = try library.addMark(on: book, value: nil, label: "#15")
        #expect(mark.isMark)
        #expect(mark.progressLabel == "15")
        #expect(mark.progressSourceID == "1015")
        #expect(mark.progressValue == 2)
        #expect(mark.progressUnit == "issue")

        let annual = try library.addMark(on: book, value: nil, label: "annual 1")
        #expect(annual.progressLabel == "Annual 1")
        #expect(annual.progressSourceID == "1099")
    }

    @Test func aMissingLabelGetsAPlaceholderUntilTheListHasIt() throws {
        let book = try series()
        let mark = try library.addMark(on: book, value: nil, label: "17")
        #expect(mark.progressValue == 17)
        #expect(mark.progressSourceID == nil)

        var items = Self.list.items
        items.append(Self.item(1017, "17", "2026-12-30"))
        try library.replaceIssueList(IssueList(items: items), on: book)
        #expect(book.currentStop(in: book.openReading!)?.value == 5)
        #expect(mark.progressValue == 17)
    }

    @Test func markWithNoLabelTakesTheNextIssue() throws {
        let book = try series()
        try library.addMark(on: book, value: nil, label: "15")
        let next = try library.addMark(on: book, value: nil, label: nil)
        #expect(next.progressLabel == "16")
        #expect(next.progressSourceID == "1016")
    }

    @Test func markWithNoLabelAndNoListThrows() throws {
        let book = try series(list: nil)
        #expect(throws: LibraryError.issueNeeded) { try library.addMark(on: book, value: nil, label: nil) }
    }

    @Test func markWithNoOpenReadingThrows() throws {
        let book = try series()
        try library.stopReading(book)
        #expect(throws: LibraryError.noOpenReading) { try library.addMark(on: book, value: nil, label: "15") }
    }

    @Test func theStopIsTheFurthestIssue() throws {
        let book = try series()
        let fifteen = try library.addMark(on: book, value: nil, label: "#15")
        let note = try library.startEntry(for: book)
        note.body = "Went back to #14."
        try library.setIssue("14", on: note)
        #expect(stopLabel(book) == "15")

        try library.delete(fifteen)
        #expect(stopLabel(book) == "14")
    }

    @Test func setIssueByMetronID() throws {
        let book = try series()
        let entry = try library.startEntry(for: book)
        try library.setIssue(metronID: 1016, label: "16", on: entry)
        #expect(entry.progressSourceID == "1016")
        #expect(entry.progressValue == 3)
        #expect(entry.progressLabel == "16")
        #expect(entry.progressUnit == "issue")
    }

    @Test func setIssueChecks() throws {
        let book = try series()
        let entry = try library.startEntry(for: book)
        #expect(throws: LibraryError.blankIssue) { try library.setIssue(" # ", on: entry) }

        let pages = try self.book()
        let pageEntry = try library.startEntry(for: pages)
        #expect(throws: LibraryError.notASeries) { try library.setIssue("15", on: pageEntry) }

        let review = try library.finish(book)
        #expect(throws: LibraryError.progressOnReview) { try library.setIssue("15", on: review) }
    }

    @Test func setProgressRefusesSeriesAndMarks() throws {
        let book = try series()
        let entry = try library.startEntry(for: book)
        #expect(throws: LibraryError.useIssue) { try library.setProgress(3, on: entry) }

        let pages = try self.book()
        let mark = try library.addMark(on: pages, value: 100, label: nil)
        #expect(throws: LibraryError.progressOnMark) { try library.setProgress(120, on: mark) }
    }

    @Test func markOnABookChecksTheTotal() throws {
        let pages = try book()
        let mark = try library.addMark(on: pages, value: 142, label: nil)
        #expect(mark.isMark)
        #expect(mark.progressValue == 142)
        #expect(mark.progressUnit == "page")
        #expect(throws: LibraryError.progress(.overTotal(320, .page))) {
            try library.addMark(on: pages, value: 321, label: nil)
        }
        #expect(throws: LibraryError.invalidCount) { try library.addMark(on: pages, value: nil, label: nil) }
    }

    @Test func replaceIssueListLeavesEntriesAlone() throws {
        let book = try series(list: nil)
        let mark = try library.addMark(on: book, value: nil, label: "15")
        try library.replaceIssueList(Self.list, on: book)
        #expect(book.issues == Self.list)
        #expect(book.issueListFetchedAt != nil)
        #expect(mark.progressValue == 15)
        #expect(mark.progressSourceID == nil)
    }

    // MARK: Resume

    @Test func resumeReopensAndKeepsEntries() throws {
        let book = try series()
        try library.addMark(on: book, value: nil, label: "15")
        try library.stopReading(book)
        #expect(!book.isCurrent)

        try library.resume(book)
        #expect(book.isCurrent)
        #expect(book.readings?.count == 1)
        #expect(stopLabel(book) == "15")
        #expect(throws: LibraryError.notStopped) { try library.resume(book) }
    }

    @Test func resumeAfterFinishKeepsTheReview() throws {
        let book = try series()
        let review = try library.finish(book)
        try library.resume(book)
        #expect(book.isCurrent)
        #expect(book.openReading?.reviewEntry?.id == review.id)
    }

    // MARK: Duplicates

    @Test func seriesDuplicateIsAHardMatchByMetronID() throws {
        let book = try series()
        guard case .current(let found)? = try library.duplicate(ofSeriesNamed: "Something Else", metronID: 7700)
        else { Issue.record("expected .current"); return }
        #expect(found.id == book.id)

        try library.stopReading(book)
        guard case .finished? = try library.duplicate(ofSeriesNamed: "x", metronID: 7700)
        else { Issue.record("expected .finished"); return }
    }

    @Test func manualSeriesIsAPossibleMatchByName() throws {
        let saga = try library.addManualSeries(name: "Saga", publisher: nil)
        guard case .possible(let found)? = try library.duplicate(ofSeriesNamed: "saga", metronID: nil)
        else { Issue.record("expected .possible"); return }
        #expect(found.id == saga.id)
    }

    @Test func aBookNamedTheSameIsNeither() throws {
        _ = try book("Saga")
        #expect(try library.duplicate(ofSeriesNamed: "Saga", metronID: nil) == nil)

        _ = try library.addManualSeries(name: "Dune", publisher: nil)
        let candidate = BookCandidate(title: "Dune", author: "", isbn: nil, pageCount: nil,
                                      coverURL: nil, year: nil, source: .manual, sourceID: nil)
        #expect(try library.duplicate(of: candidate) == nil)
    }
}

