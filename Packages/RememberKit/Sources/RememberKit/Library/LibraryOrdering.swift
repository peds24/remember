import Foundation

/// Sorting and matching shared by `Library` and the views' `@Query` results.
public enum LibraryOrdering {
    /// Books being read, most recently active first, then by title.
    public static func currentReads(_ books: [Book]) -> [Book] {
        books.filter(\.isCurrent).sorted {
            if $0.latestActivity != $1.latestActivity { return $0.latestActivity > $1.latestActivity }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// Finished or stopped books, most recently ended first, then by title.
    public static func finished(_ books: [Book]) -> [Book] {
        books.filter { !$0.isCurrent }.sorted {
            let a = $0.latestReading?.endedAt ?? .distantPast
            let b = $1.latestReading?.endedAt ?? .distantPast
            if a != b { return a > b }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// Title and author made comparable for "possible duplicate" checks:
    /// lowercase, no accents, punctuation turned into spaces, spaces squeezed.
    public static func normalizedKey(title: String, author: String) -> String {
        "\(normalize(title))|\(normalize(author))"
    }

    private static func normalize(_ text: String) -> String {
        let folded = text.lowercased().folding(options: .diacriticInsensitive, locale: nil)
        let spaced = String(folded.unicodeScalars.map {
            CharacterSet.alphanumerics.contains($0) ? Character($0) : " "
        })
        return spaced.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
