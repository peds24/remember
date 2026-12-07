import Foundation

/// Everything `Library` can refuse, with the message the UI shows.
public enum LibraryError: Error, Equatable, LocalizedError, Sendable {
    case blankTitle
    case invalidCount
    case noOpenReading
    case alreadyOpen
    case nothingToUndo
    case unitLocked
    case invalidRating
    case progressOnReview
    case progress(ProgressError)
    case saveFailed(String)
    case progressOnMark
    case useIssue
    case notASeries
    case blankIssue
    case issueNeeded
    case notStopped

    public var errorDescription: String? {
        switch self {
        case .blankTitle: "Title can't be empty."
        case .invalidCount: "Page and chapter counts have to be 1 or more."
        case .noOpenReading: "You're not reading this book right now."
        case .alreadyOpen: "You're already reading this."
        case .nothingToUndo: "There's nothing to undo."
        case .unitLocked: "Can't switch between pages and chapters after you've logged progress."
        case .invalidRating: "Ratings go from 1 to 5."
        case .progressOnReview: "Review entries don't have a stopping point."
        case .progress(let error): error.message
        case .saveFailed(let reason): "Couldn't save: \(reason)"
        case .progressOnMark: "A mark can't change. Delete it and mark again."
        case .useIssue: "Series use issues, not pages."
        case .notASeries: "Only series have issues."
        case .blankIssue: "Type an issue number."
        case .issueNeeded: "Type the issue, like #15."
        case .notStopped: "This series is still being read."
        }
    }
}
