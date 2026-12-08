import Foundation

/// The command bar's verbs. Each can be typed as any prefix that's unique.
public enum CommandVerb: String, CaseIterable, Sendable {
    case add, write, remember, finish, mark
}

/// What's typed in the command bar, split into a verb and the rest.
public struct ParsedCommand: Equatable, Sendable {
    /// Set only when exactly one verb matches the first word.
    public var verb: CommandVerb?
    /// Everything after the first word, trimmed at the ends.
    public var query: String
    /// Every verb the first word could still be.
    public var verbCandidates: [CommandVerb]
    /// Nothing typed yet (or only spaces): the bar lists where I left off.
    public var isBlank = false
}
