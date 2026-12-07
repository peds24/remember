import Foundation

/// What to say about the next issue after I save one.
public enum NextIssueResult: Equatable, Sendable {
    /// It's out (today counts), so ask if I want to start it.
    case askToStart(IssueList.Item)
    /// It comes out later, on `day` (`yyyy-MM-dd`).
    case comesOut(IssueList.Item, day: String)
    /// It's listed with no release date.
    case noDate(IssueList.Item)
    /// There's no list, or I'm at the last issue.
    case nothing
}

public enum NextIssueCheck {
    /// Looks at the issue after `position` (the first one when it's nil).
    /// Days are compared as strings, so an issue out today asks to start.
    public static func result(list: IssueList?, position: Int?, today: String) -> NextIssueResult {
        guard let next = list?.next(after: position) else { return .nothing }
        guard let day = next.releaseDay else { return .noDate(next) }
        return day <= today ? .askToStart(next) : .comesOut(next, day: day)
    }
}
