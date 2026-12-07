import Foundation

/// A `mark` suggestion: the book or series, and where I typed I stopped.
public struct MarkMatch {
    public let book: Book
    /// The page or issue typed after the title, if any.
    public let location: String?

    /// "Absolute Batman (2024) · #16" or "Dune · page 142".
    public var text: String {
        if book.isSeries {
            var title = book.title
            if let year = book.startYear { title += " (\(year))" }
            let issue = location ?? book.openReading.flatMap { reading in
                book.issues?.next(after: book.currentStop(in: reading)?.value)?.label
            }
            return issue.map { "\(title) · #\($0)" } ?? title
        }
        return location.map { "\(book.title) · \(book.unit.rawString) \($0)" } ?? book.title
    }
}

public enum BookMatcher {
    /// Titles that start with the query come first, then titles that contain
    /// it, each newest activity first, then by title. Case and accents are
    /// ignored. An empty query gives the newest books.
    public static func match(_ query: String, in books: [Book], limit: Int = 5) -> [Book] {
        Array(ranked(query, in: books).prefix(limit))
    }

    /// Suggestions for `mark <title> [where]`, from current reads only.
    ///
    /// 1.  With a `#`, the text before the last `#` is a series title and the
    ///     text after it is the issue.
    /// 2.  Ending in a space and a whole number, the text before it is a
    ///     book title and the number is the page or chapter.
    /// 3.  The whole query matches any current read, with no location.
    ///
    /// A whole-query match whose title is exactly the query comes first, then
    /// matches from steps 1 and 2, then the rest of step 3. A book shows once.
    public static func matchMark(_ query: String, in books: [Book], limit: Int = 5) -> [MarkMatch] {
        let current = books.filter(\.isCurrent)
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var split: [MarkMatch] = []

        if let hash = query.lastIndex(of: "#") {
            let title = query[..<hash].trimmingCharacters(in: .whitespaces)
            let issue = query[query.index(after: hash)...].trimmingCharacters(in: .whitespaces)
            split += ranked(title, in: current.filter(\.isSeries))
                .map { MarkMatch(book: $0, location: issue.isEmpty ? nil : issue) }
        }
        if let match = query.firstMatch(of: /^(.+)\s+(\d+)$/) {
            let title = String(match.output.1).trimmingCharacters(in: .whitespaces)
            split += ranked(title, in: current.filter { !$0.isSeries })
                .map { MarkMatch(book: $0, location: String(match.output.2)) }
        }

        let whole = ranked(query, in: current).map { MarkMatch(book: $0, location: nil) }
        let key = LibraryOrdering.normalizedKey(title: query, author: "")
        let exact = whole.filter { LibraryOrdering.normalizedKey(title: $0.book.title, author: "") == key }

        var seen = Set<UUID>()
        return (exact + split + whole).filter { seen.insert($0.book.id).inserted }.prefix(limit).map { $0 }
    }

    // MARK: Helpers

    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    private static func ranked(_ query: String, in books: [Book]) -> [Book] {
        let byActivity = books.sorted {
            if $0.latestActivity != $1.latestActivity { return $0.latestActivity > $1.latestActivity }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
        guard !query.isEmpty else { return byActivity }
        let prefix = byActivity.filter { $0.title.range(of: query, options: options.union(.anchored)) != nil }
        let contains = byActivity.filter {
            $0.title.range(of: query, options: options) != nil
                && $0.title.range(of: query, options: options.union(.anchored)) == nil
        }
        return prefix + contains
    }
}
