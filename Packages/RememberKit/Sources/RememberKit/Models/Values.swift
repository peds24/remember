import Foundation

/// How progress is counted: pages or chapters for books, issues for a comic
/// series. Stored as a plain string so a unit added later survives being
/// read by an older app.
public enum ProgressUnit: Hashable, Sendable {
    case page
    case chapter
    case issue
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "page": self = .page
        case "chapter": self = .chapter
        case "issue": self = .issue
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .page: "page"
        case .chapter: "chapter"
        case .issue: "issue"
        case .unknown(let s): s
        }
    }
}

/// A normal session entry, the review written when a book is finished, or a
/// mark: a stopping point saved with no text.
public enum EntryKind: Hashable, Sendable {
    case session
    case review
    case mark
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "session": self = .session
        case "review": self = .review
        case "mark": self = .mark
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .session: "session"
        case .review: "review"
        case .mark: "mark"
        case .unknown(let s): s
        }
    }
}

/// Where a book's details came from.
public enum BookSource: Hashable, Sendable {
    case openLibrary
    case googleBooks
    case manual
    case metron
    /// The Grand Comics Database, for a trade only it knew.
    case gcd
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "openlibrary": self = .openLibrary
        case "googlebooks": self = .googleBooks
        case "manual": self = .manual
        case "metron": self = .metron
        case "gcd": self = .gcd
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .openLibrary: "openlibrary"
        case .googleBooks: "googlebooks"
        case .manual: "manual"
        case .metron: "metron"
        case .gcd: "gcd"
        case .unknown(let s): s
        }
    }
}

/// Why a reading ended.
public enum EndedReason: Hashable, Sendable {
    case finished
    case stopped
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "finished": self = .finished
        case "stopped": self = .stopped
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .finished: "finished"
        case .stopped: "stopped"
        case .unknown(let s): s
        }
    }
}

/// What kind of thing a `Book` row is: a book, a comic collected edition
/// (read by pages, like a book), or a comic series (read by issue).
public enum BookFormat: Hashable, Sendable {
    case book
    case collected
    case series
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "book": self = .book
        case "collected": self = .collected
        case "series": self = .series
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .book: "book"
        case .collected: "collected"
        case .series: "series"
        case .unknown(let s): s
        }
    }
}
