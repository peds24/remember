import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct LibraryTests {
    let container: ModelContainer
    let library: Library

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    private func candidate(
        _ title: String = "Project Hail Mary",
        author: String = "Andy Weir",
        isbn: String? = nil,
        pageCount: Int? = 320,
        source: BookSource = .openLibrary,
        sourceID: String? = nil
    ) -> BookCandidate {
        BookCandidate(title: title, author: author, isbn: isbn, pageCount: pageCount,
                      coverURL: nil, year: nil, source: source, sourceID: sourceID)
    }

    private func count<T: PersistentModel>(_ type: T.Type) throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<T>())
    }

    // MARK: addBook

    @Test func addBookCreatesBookAndOpenReading() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        #expect(try count(Book.self) == 1)
        #expect(book.readings?.count == 1)
        #expect(book.openReading != nil)
        #expect(book.isCurrent)
        #expect(book.unit == .page)
        #expect(book.pageCount == 320)
    }

    @Test func addBookRejectsBlankTitle() {
        #expect(throws: LibraryError.blankTitle) {
            try library.addBook(candidate("   "), unit: .page, chapterCount: nil, cover: nil)
        }
    }

    @Test func addBookRejectsZeroPageCount() {
        #expect(throws: LibraryError.invalidCount) {
            try library.addBook(candidate(pageCount: 0), unit: .page, chapterCount: nil, cover: nil)
        }
    }

    // MARK: Queries

    @Test func queriesFindBooksAndEntries() throws {
        let a = try library.addBook(candidate("A"), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.addBook(candidate("B"), unit: .page, chapterCount: nil, cover: nil)
        let entry = try library.startEntry(for: a)
        #expect(try library.allBooks().count == 2)
        #expect(try library.book(id: a.id)?.title == "A")
        #expect(try library.entry(id: entry.id)?.id == entry.id)
        #expect(try library.book(id: UUID()) == nil)
        #expect(try library.entry(id: UUID()) == nil)
    }

    // MARK: duplicate

    @Test func sameIsbnOnCurrentBookIsCurrentMatch() throws {
        _ = try library.addBook(candidate(isbn: "9780593135204"), unit: .page, chapterCount: nil, cover: nil)
        let match = try library.duplicate(of: candidate("Other title", isbn: "9780593135204"))
        guard case .current = match else { Issue.record("got \(String(describing: match))"); return }
    }

    @Test func sameIsbnOnFinishedBookIsFinishedMatch() throws {
        let book = try library.addBook(candidate(isbn: "9780593135204"), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.finish(book)
        let match = try library.duplicate(of: candidate(isbn: "9780593135204"))
        guard case .finished = match else { Issue.record("got \(String(describing: match))"); return }
    }

    @Test func sameSourceAndSourceIDIsCurrentMatch() throws {
        _ = try library.addBook(candidate("X", sourceID: "/works/OL1W"), unit: .page, chapterCount: nil, cover: nil)
        let match = try library.duplicate(of: candidate("Y", author: "Z", sourceID: "/works/OL1W"))
        guard case .current = match else { Issue.record("got \(String(describing: match))"); return }
    }

    @Test func normalizedTitleAndAuthorIsPossibleMatch() throws {
        _ = try library.addBook(candidate("Project Hail Mary", author: "Andy Weir"), unit: .page, chapterCount: nil, cover: nil)
        let match = try library.duplicate(of: candidate("Project  Hail-Mary", author: "andy weir", source: .googleBooks))
        guard case .possible = match else { Issue.record("got \(String(describing: match))"); return }
        #expect(LibraryOrdering.normalizedKey(title: "Project  Hail-Mary", author: "andy weir")
                == "project hail mary|andy weir")
    }

    @Test func manualCandidateWithSameTitleAndAuthorIsPossibleMatch() throws {
        _ = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let match = try library.duplicate(of: .manual(title: "Project Hail Mary", author: "Andy Weir", pageCount: nil))
        guard case .possible = match else { Issue.record("got \(String(describing: match))"); return }
    }

    @Test func differentBooksDontMatch() throws {
        _ = try library.addBook(candidate(isbn: "9780593135204", sourceID: "/works/OL1W"), unit: .page, chapterCount: nil, cover: nil)
        let match = try library.duplicate(of: candidate("Dune", author: "Frank Herbert", isbn: "9780441013593", sourceID: "/works/OL2W"))
        #expect(match == nil)
    }

    // MARK: Ordering

    @Test func currentReadsPutNewestActivityFirst() throws {
        let old = try library.addBook(candidate("Old"), unit: .page, chapterCount: nil, cover: nil)
        let active = try library.addBook(candidate("Active"), unit: .page, chapterCount: nil, cover: nil)
        let noEntries = try library.addBook(candidate("No entries"), unit: .page, chapterCount: nil, cover: nil)
        old.addedAt = Date(timeIntervalSince1970: 100)
        active.addedAt = Date(timeIntervalSince1970: 100)
        noEntries.addedAt = Date(timeIntervalSince1970: 500)
        let entry = try library.startEntry(for: active)
        entry.createdAt = Date(timeIntervalSince1970: 900)
        let oldEntry = try library.startEntry(for: old)
        oldEntry.createdAt = Date(timeIntervalSince1970: 200)
        #expect(try library.currentReads().map(\.title) == ["Active", "No entries", "Old"])
    }

    @Test func finishedBooksPutNewestEndFirstThenTitle() throws {
        let b = try library.addBook(candidate("B"), unit: .page, chapterCount: nil, cover: nil)
        let a = try library.addBook(candidate("A"), unit: .page, chapterCount: nil, cover: nil)
        let c = try library.addBook(candidate("C"), unit: .page, chapterCount: nil, cover: nil)
        for book in [a, b, c] { _ = try library.finish(book) }
        a.latestReading?.endedAt = Date(timeIntervalSince1970: 100)
        b.latestReading?.endedAt = Date(timeIntervalSince1970: 100)
        c.latestReading?.endedAt = Date(timeIntervalSince1970: 300)
        #expect(try library.finishedBooks().map(\.title) == ["C", "A", "B"])
    }

    // MARK: Entries

    @Test func startEntryOnFinishedBookThrows() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.finish(book)
        #expect(throws: LibraryError.noOpenReading) { try library.startEntry(for: book) }
    }

    @Test func setProgressCopiesTheUnit() throws {
        let book = try library.addBook(candidate(), unit: .chapter, chapterCount: 20, cover: nil)
        let entry = try library.startEntry(for: book)
        try library.setProgress(7, on: entry)
        #expect(entry.progressValue == 7)
        #expect(entry.unitValue == .chapter)
    }

    @Test func setProgressOverTotalThrows() throws {
        let book = try library.addBook(candidate(pageCount: 320), unit: .page, chapterCount: nil, cover: nil)
        let entry = try library.startEntry(for: book)
        #expect(throws: LibraryError.progress(.overTotal(320, .page))) {
            try library.setProgress(321, on: entry)
        }
        #expect(entry.progressValue == nil)
    }

    @Test func setProgressRaisingTotalUpdatesPageCount() throws {
        let book = try library.addBook(candidate(pageCount: 320), unit: .page, chapterCount: nil, cover: nil)
        let entry = try library.startEntry(for: book)
        try library.setProgress(321, on: entry, raisingTotal: true)
        #expect(book.pageCount == 321)
        #expect(entry.progressValue == 321)
    }

    @Test func setProgressOnReviewThrows() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let review = try library.finish(book)
        #expect(throws: LibraryError.progressOnReview) { try library.setProgress(10, on: review) }
    }

    // MARK: finish

    @Test func finishEndsTheReadingAndReturnsAReview() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let review = try library.finish(book)
        let reading = try #require(book.latestReading)
        #expect(reading.endedAt != nil)
        #expect(reading.endedReasonValue == .finished)
        #expect(review.kindValue == .review)
        #expect(review.reading?.id == reading.id)
        #expect(!book.isCurrent)
    }

    @Test func finishWithNoOpenReadingThrows() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.finish(book)
        #expect(throws: LibraryError.noOpenReading) { try library.finish(book) }
    }

    @Test func finishAfterUndoReusesTheReview() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let first = try library.finish(book)
        try library.undoFinish(book)
        let second = try library.finish(book)
        #expect(first.id == second.id)
        let reviews = book.latestReading?.entries?.filter { $0.kindValue == .review } ?? []
        #expect(reviews.count == 1)
    }

    // MARK: undoFinish

    @Test func undoFinishReopensTheReading() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.finish(book)
        try library.undoFinish(book)
        #expect(book.latestReading?.endedAt == nil)
        #expect(book.latestReading?.endedReason == nil)
        #expect(book.isCurrent)
    }

    @Test func undoFinishOnOpenReadingThrows() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        #expect(throws: LibraryError.nothingToUndo) { try library.undoFinish(book) }
    }

    // MARK: stopReading

    @Test func stopReadingEndsWithoutReview() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        try library.stopReading(book)
        let reading = try #require(book.latestReading)
        #expect(reading.endedReasonValue == .stopped)
        #expect(reading.reviewEntry == nil)
        #expect(!book.isCurrent)
    }

    @Test func stopReadingWithNoOpenReadingThrows() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        try library.stopReading(book)
        #expect(throws: LibraryError.noOpenReading) { try library.stopReading(book) }
    }

    // MARK: readAgain

    @Test func readAgainStartsASecondReading() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.finish(book)
        let second = try library.readAgain(book)
        #expect(second.ordinal == 2)
        #expect(book.isCurrent)
        let entry = try library.startEntry(for: book)
        #expect(entry.reading?.id == second.id)
    }

    @Test func readAgainWhileOpenThrows() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        #expect(throws: LibraryError.alreadyOpen) { try library.readAgain(book) }
    }

    // MARK: setRating

    @Test func setRatingChecksTheRange() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let reading = try #require(book.latestReading)
        #expect(throws: LibraryError.invalidRating) { try library.setRating(0, on: reading) }
        #expect(throws: LibraryError.invalidRating) { try library.setRating(6, on: reading) }
        try library.setRating(4, on: reading)
        #expect(reading.rating == 4)
        try library.setRating(nil, on: reading)
        #expect(reading.rating == nil)
    }

    // MARK: updateBook

    @Test func updateBookLocksTheUnitOnceThereIsProgress() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        try library.updateBook(book, title: "PHM", author: "Weir", pageCount: 400, chapterCount: 30, unit: .chapter)
        #expect(book.unit == .chapter)
        #expect(book.title == "PHM")
        let entry = try library.startEntry(for: book)
        try library.setProgress(3, on: entry)
        #expect(throws: LibraryError.unitLocked) {
            try library.updateBook(book, title: "PHM", author: "Weir", pageCount: 400, chapterCount: 30, unit: .page)
        }
    }

    @Test func updateBookChecksTitleAndCounts() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        #expect(throws: LibraryError.blankTitle) {
            try library.updateBook(book, title: " ", author: "", pageCount: nil, chapterCount: nil, unit: .page)
        }
        #expect(throws: LibraryError.invalidCount) {
            try library.updateBook(book, title: "T", author: "", pageCount: 0, chapterCount: nil, unit: .page)
        }
    }

    // MARK: Deleting

    @Test func deleteBookRemovesReadingsAndEntries() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        _ = try library.startEntry(for: book)
        _ = try library.finish(book)
        try library.deleteBook(book)
        #expect(try count(Book.self) == 0)
        #expect(try count(Reading.self) == 0)
        #expect(try count(Entry.self) == 0)
    }

    @Test func deleteEntryRemovesOnlyThatEntry() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let keep = try library.startEntry(for: book)
        let drop = try library.startEntry(for: book)
        try library.delete(drop)
        #expect(try count(Entry.self) == 1)
        #expect(try library.entry(id: keep.id) != nil)
        #expect(try count(Book.self) == 1)
    }

    // MARK: save

    @Test func savedBookIsVisibleFromAnotherContext() throws {
        let book = try library.addBook(candidate(), unit: .page, chapterCount: nil, cover: nil)
        let other = ModelContext(container)
        let id = book.id
        let found = try other.fetch(FetchDescriptor<Book>(predicate: #Predicate { $0.id == id }))
        #expect(found.count == 1)
    }
}
