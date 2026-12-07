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
            !$0.isSeries && LibraryOrdering.normalizedKey(title: $0.title, author: $0.author) == key
        }) {
            return .possible(possible)
        }
        return nil
    }

    /// A series with the same Metron ID (hard), or a series with the same
    /// name once normalized (possible). A manual series passes `metronID: nil`.
    public func duplicate(ofSeriesNamed name: String, metronID: Int?) throws -> DuplicateMatch? {
        let books = try allBooks()
        if let metronID,
           let hard = books.first(where: { $0.source == BookSource.metron.rawString && $0.sourceID == String(metronID) }) {
            return hard.isCurrent ? .current(hard) : .finished(hard)
        }
        let key = LibraryOrdering.normalizedKey(title: name, author: "")
        if let possible = books.first(where: {
            $0.isSeries && LibraryOrdering.normalizedKey(title: $0.title, author: "") == key
        }) {
            return .possible(possible)
        }
        return nil
    }

    // MARK: Adding

    @discardableResult
    public func addBook(_ candidate: BookCandidate, unit: ProgressUnit, chapterCount: Int?,
                        cover: Data?, format: BookFormat = .book) throws -> Book {
        precondition(format != .series, "Series are added with addSeries or addManualSeries.")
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
        book.format = format.rawString
        return try insertWithReading(book)
    }

    /// A Metron series, tracked by issue. `writers` becomes the author.
    @discardableResult
    public func addSeries(_ series: SeriesCandidate, writers: String, issues: IssueList?,
                          cover: Data?) throws -> Book {
        try checkTitle(series.name)
        let book = Book(title: series.name, author: writers)
        book.format = BookFormat.series.rawString
        book.progressUnit = ProgressUnit.issue.rawString
        book.source = BookSource.metron.rawString
        book.sourceID = String(series.metronID)
        book.startYear = series.startYear
        book.publisher = series.publisher
        book.coverImage = cover
        if let issues {
            book.issueList = issues.encoded()
            book.issueListFetchedAt = .now
        }
        return try insertWithReading(book)
    }

    /// A series typed in by hand. It has no issue list.
    @discardableResult
    public func addManualSeries(name: String, publisher: String?) throws -> Book {
        try checkTitle(name)
        let book = Book(title: name, author: "")
        book.format = BookFormat.series.rawString
        book.progressUnit = ProgressUnit.issue.rawString
        book.source = BookSource.manual.rawString
        book.publisher = publisher
        return try insertWithReading(book)
    }

    /// Fills in a cover found later. A book that has one keeps it.
    public func setCoverIfMissing(_ data: Data, on book: Book) throws {
        guard book.coverImage == nil else { return }
        book.coverImage = data
        try save()
    }

    private func insertWithReading(_ book: Book) throws -> Book {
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
        guard !entry.isMark else { throw LibraryError.progressOnMark }
        guard let book = entry.book else { throw LibraryError.noOpenReading }
        guard !book.isSeries else { throw LibraryError.useIssue }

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

    /// Records "read to here" with no writing. A book needs `value`, checked
    /// like `setProgress`. A series takes a typed label, or the issue after
    /// where I stopped when there's no label.
    @discardableResult
    public func addMark(on book: Book, value: Int?, label: String?) throws -> Entry {
        guard let reading = book.openReading else { throw LibraryError.noOpenReading }
        let mark = Entry(kind: .mark)

        if book.isSeries {
            let typed = label.map(Self.cleanIssue) ?? ""
            if typed.isEmpty {
                guard let next = book.issues?.next(after: book.currentStop(in: reading)?.value) else {
                    throw LibraryError.issueNeeded
                }
                apply(issue: next.label, metronID: next.metronID, to: mark, book: book, reading: reading)
            } else {
                apply(issue: typed, metronID: nil, to: mark, book: book, reading: reading)
            }
        } else {
            guard let value else { throw LibraryError.invalidCount }
            switch ProgressValidator.validate(value, total: book.total, unit: book.unit) {
            case .failure(let error): throw LibraryError.progress(error)
            case .success(let accepted):
                mark.progressValue = accepted
                mark.progressUnit = book.progressUnit
            }
        }
        context.insert(mark)
        mark.reading = reading
        try save()
        return mark
    }

    /// Sets a series entry's issue from what I typed ("#15", "Annual 1").
    public func setIssue(_ label: String, on entry: Entry) throws {
        let (book, reading) = try issueTarget(entry)
        let typed = Self.cleanIssue(label)
        guard !typed.isEmpty else { throw LibraryError.blankIssue }
        apply(issue: typed, metronID: nil, to: entry, book: book, reading: reading)
        try save()
    }

    /// Sets a series entry's issue when the Metron ID is already known.
    public func setIssue(metronID: Int, label: String, on entry: Entry) throws {
        let (book, reading) = try issueTarget(entry)
        let typed = Self.cleanIssue(label)
        guard !typed.isEmpty else { throw LibraryError.blankIssue }
        apply(issue: typed, metronID: metronID, to: entry, book: book, reading: reading)
        try save()
    }

    /// Saves a fresh issue list. Entries keep what they stored; positions
    /// are worked out from the list when they're needed.
    public func replaceIssueList(_ list: IssueList, on book: Book) throws {
        book.issueList = list.encoded()
        book.issueListFetchedAt = .now
        try save()
    }

    private func issueTarget(_ entry: Entry) throws -> (Book, Reading) {
        guard entry.kindValue != .review else { throw LibraryError.progressOnReview }
        guard !entry.isMark else { throw LibraryError.progressOnMark }
        guard let reading = entry.reading, let book = reading.book else { throw LibraryError.noOpenReading }
        guard book.isSeries else { throw LibraryError.notASeries }
        return (book, reading)
    }

    /// Matches the issue against the saved list, by ID first, then label.
    /// With no match it keeps the label and a placeholder position.
    private func apply(issue label: String, metronID: Int?, to entry: Entry, book: Book, reading: Reading) {
        let list = book.issues
        let matched: IssueList.Item? = {
            guard let list else { return nil }
            if let metronID, let position = list.position(ofMetronID: metronID) {
                return list.items[position - 1]
            }
            return list.position(ofLabel: label).map { list.items[$0 - 1] }
        }()

        entry.progressUnit = ProgressUnit.issue.rawString
        if let matched, let position = list?.position(ofMetronID: matched.metronID) {
            entry.progressLabel = matched.label
            entry.progressSourceID = String(matched.metronID)
            entry.progressValue = position
        } else {
            let others = (reading.entries ?? []).filter { $0.id != entry.id }
            let highest = others.compactMap { other -> Int? in
                guard other.unitValue == .issue else { return nil }
                return list?.position(for: other) ?? other.progressValue
            }.max()
            entry.progressLabel = label
            entry.progressSourceID = metronID.map(String.init)
            entry.progressValue = IssueList.placeholderPosition(label: label, highest: highest)
        }
    }

    /// Trims and drops a leading "#".
    static func cleanIssue(_ label: String) -> String {
        var text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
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
        try reopenLatest(book, otherwise: .nothingToUndo)
    }

    /// Picks a stopped or finished series back up, in the same reading.
    public func resume(_ book: Book) throws {
        try reopenLatest(book, otherwise: .notStopped)
    }

    /// Reopens the newest reading if it has ended, keeping its entries and
    /// any review.
    private func reopenLatest(_ book: Book, otherwise error: LibraryError) throws {
        guard let reading = book.latestReading, reading.endedAt != nil else { throw error }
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

    public func updateSeries(_ book: Book, title: String, publisher: String?) throws {
        try checkTitle(title)
        book.title = title
        book.publisher = publisher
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
