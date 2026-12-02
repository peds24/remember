import Foundation
import SwiftData

/// How a candidate matches a book that's already in the library.
public enum DuplicateMatch {
    /// Same ISBN or same source ID, and the book is being read.
    case current(Book)
    /// Same ISBN or same source ID, and the book is finished.
    case finished(Book)
    /// Same title and author once normalized.
    case possible(Book)
}

/// Makes every data change except typing in an entry's body, which the editor
/// writes to `entry.body` directly. Every change ends with a save.
@MainActor
public final class Library {
    public let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    // MARK: Queries

    public func allBooks() throws -> [Book] {
        try context.fetch(FetchDescriptor<Book>())
    }

    public func currentReads() throws -> [Book] {
        LibraryOrdering.currentReads(try allBooks())
    }

    public func finishedBooks() throws -> [Book] {
        LibraryOrdering.finished(try allBooks())
    }

    public func book(id: UUID) throws -> Book? {
        try context.fetch(FetchDescriptor<Book>(predicate: #Predicate { $0.id == id })).first
    }

    public func entry(id: UUID) throws -> Entry? {
        try context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == id })).first
    }

    // MARK: Duplicates

    public func duplicate(of candidate: BookCandidate) throws -> DuplicateMatch? {
        let books = try allBooks()
        let hard = books.first { book in
            if let isbn = candidate.isbn, book.isbn == isbn { return true }
            if let sourceID = candidate.sourceID,
               book.sourceID == sourceID, book.source == candidate.source.rawString { return true }
            return false
        }
        if let hard {
            return hard.isCurrent ? .current(hard) : .finished(hard)
        }
        let key = LibraryOrdering.normalizedKey(title: candidate.title, author: candidate.author)
        if let possible = books.first(where: {
            LibraryOrdering.normalizedKey(title: $0.title, author: $0.author) == key
        }) {
            return .possible(possible)
        }
        return nil
    }

    // MARK: Adding

    @discardableResult
    public func addBook(_ candidate: BookCandidate, unit: ProgressUnit, chapterCount: Int?,
                        cover: Data?) throws -> Book {
        try checkTitle(candidate.title)
        try checkCounts(candidate.pageCount, chapterCount)

        let book = Book(title: candidate.title, author: candidate.author)
        book.isbn = candidate.isbn
        book.pageCount = candidate.pageCount
        book.chapterCount = chapterCount
        book.progressUnit = unit.rawString
        book.coverImage = cover
        book.source = candidate.source.rawString
        book.sourceID = candidate.sourceID
        context.insert(book)

        let reading = Reading()
        context.insert(reading)
        reading.book = book

        try save()
        return book
    }

    // MARK: Entries

    @discardableResult
    public func startEntry(for book: Book) throws -> Entry {
        guard let reading = book.openReading else { throw LibraryError.noOpenReading }
        let entry = Entry(kind: .session)
        context.insert(entry)
        entry.reading = reading
        try save()
        return entry
    }

    public func setProgress(_ value: Int, on entry: Entry, raisingTotal: Bool = false) throws {
        guard entry.kindValue != .review else { throw LibraryError.progressOnReview }
        guard let book = entry.book else { throw LibraryError.noOpenReading }

        if raisingTotal, value > (book.total ?? 0) {
            if book.unit == .chapter { book.chapterCount = value } else { book.pageCount = value }
        }
        switch ProgressValidator.validate(value, total: book.total, unit: book.unit) {
        case .failure(let error):
            throw LibraryError.progress(error)
        case .success(let accepted):
            entry.progressValue = accepted
            entry.progressUnit = book.progressUnit
        }
        try save()
    }

    public func delete(_ entry: Entry) throws {
        context.delete(entry)
        try save()
    }

    // MARK: Readings

    /// Ends the open reading as finished and returns its review entry,
    /// reusing one left over from an undone finish.
    @discardableResult
    public func finish(_ book: Book) throws -> Entry {
        guard let reading = book.openReading else { throw LibraryError.noOpenReading }
        reading.endedAt = .now
        reading.endedReason = EndedReason.finished.rawString

        let review: Entry
        if let existing = reading.reviewEntry {
            review = existing
        } else {
            review = Entry(kind: .review)
            context.insert(review)
            review.reading = reading
        }
        try save()
        return review
    }

    public func stopReading(_ book: Book) throws {
        guard let reading = book.openReading else { throw LibraryError.noOpenReading }
        reading.endedAt = .now
        reading.endedReason = EndedReason.stopped.rawString
        try save()
    }

    public func undoFinish(_ book: Book) throws {
        guard let reading = book.latestReading, reading.endedAt != nil else {
            throw LibraryError.nothingToUndo
        }
        reading.endedAt = nil
        reading.endedReason = nil
        try save()
    }

    @discardableResult
    public func readAgain(_ book: Book) throws -> Reading {
        guard book.openReading == nil else { throw LibraryError.alreadyOpen }
        let reading = Reading()
        context.insert(reading)
        reading.book = book
        try save()
        return reading
    }

    public func setRating(_ rating: Int?, on reading: Reading) throws {
        if let rating, !(1...5).contains(rating) { throw LibraryError.invalidRating }
        reading.rating = rating
        try save()
    }

    // MARK: Books

    public func updateBook(_ book: Book, title: String, author: String, pageCount: Int?,
                           chapterCount: Int?, unit: ProgressUnit) throws {
        try checkTitle(title)
        try checkCounts(pageCount, chapterCount)
        if unit != book.unit, book.hasProgress { throw LibraryError.unitLocked }

        book.title = title
        book.author = author
        book.pageCount = pageCount
        book.chapterCount = chapterCount
        book.progressUnit = unit.rawString
        try save()
    }

    public func deleteBook(_ book: Book) throws {
        context.delete(book)
        try save()
    }

    // MARK: Saving

    public func save() throws {
        do {
            try context.save()
        } catch {
            throw LibraryError.saveFailed(error.localizedDescription)
        }
    }

    // MARK: Checks

    private func checkTitle(_ title: String) throws {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw LibraryError.blankTitle
        }
    }

    private func checkCounts(_ counts: Int?...) throws {
        if counts.contains(where: { ($0 ?? 1) < 1 }) { throw LibraryError.invalidCount }
    }
}
