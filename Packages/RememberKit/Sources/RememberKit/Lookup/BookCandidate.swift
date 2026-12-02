import Foundation

/// A book found by a lookup, or typed in by hand, before it's saved.
public struct BookCandidate: Equatable, Sendable {
    public var title: String
    public var author: String
    public var isbn: String?
    public var pageCount: Int?
    public var coverURL: URL?
    public var year: Int?
    public var source: BookSource
    public var sourceID: String?

    public init(title: String, author: String, isbn: String?, pageCount: Int?,
                coverURL: URL?, year: Int?, source: BookSource, sourceID: String?) {
        self.title = title
        self.author = author
        self.isbn = isbn
        self.pageCount = pageCount
        self.coverURL = coverURL
        self.year = year
        self.source = source
        self.sourceID = sourceID
    }

    /// What the "Add by hand" form builds.
    public static func manual(title: String, author: String, pageCount: Int?) -> BookCandidate {
        BookCandidate(title: title, author: author, isbn: nil, pageCount: pageCount,
                      coverURL: nil, year: nil, source: .manual, sourceID: nil)
    }
}
