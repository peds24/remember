import Foundation

/// What happens when I try to leave an entry.
public enum ExitDecision: Equatable, Sendable {
    case leave
    /// A blank session entry with no stopping point: delete it, then leave.
    case deleteThenLeave
    /// Ask "Where did you stop?" for a page or chapter.
    case askForProgress
    /// Ask "Which issue?", suggesting the issue after where I stopped.
    case askForIssue(suggested: String?)
}

/// The Required progress table. Session entries need a stopping point
/// before I leave them; everything else just leaves.
public enum EntryExitGuard {
    @MainActor
    public static func decide(for entry: Entry) -> ExitDecision {
        guard entry.kindValue == .session, entry.progressValue == nil else { return .leave }
        if entry.isBlank { return .deleteThenLeave }
        guard let book = entry.book, book.isSeries else { return .askForProgress }
        let position = entry.reading.flatMap { book.currentStop(in: $0)?.value }
        return .askForIssue(suggested: book.issues?.next(after: position)?.label)
    }
}
