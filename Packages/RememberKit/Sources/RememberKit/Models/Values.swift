import Foundation

/// How progress through a book is counted. Stored as a plain string so a
/// newer unit (comics' `"issue"`) survives being read by an older app.
public enum ProgressUnit: Hashable, Sendable {
    case page
    case chapter
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "page": self = .page
        case "chapter": self = .chapter
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .page: "page"
        case .chapter: "chapter"
        case .unknown(let s): s
        }
    }
}

/// A normal session entry, or the review written when a book is finished.
public enum EntryKind: Hashable, Sendable {
    case session
    case review
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "session": self = .session
        case "review": self = .review
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .session: "session"
        case .review: "review"
        case .unknown(let s): s
        }
    }
}

/// Where a book's details came from.
public enum BookSource: Hashable, Sendable {
    case openLibrary
    case googleBooks
    case manual
    case unknown(String)

    public init(rawString: String) {
        switch rawString {
        case "openlibrary": self = .openLibrary
        case "googlebooks": self = .googleBooks
        case "manual": self = .manual
        default: self = .unknown(rawString)
        }
    }

    public var rawString: String {
        switch self {
        case .openLibrary: "openlibrary"
        case .googleBooks: "googlebooks"
        case .manual: "manual"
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
