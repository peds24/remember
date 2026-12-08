import Foundation

/// One row under the command bar's field.
public enum CommandRow {
    /// While the first word could still be more than one verb.
    case verb(CommandVerb)
    /// A book for `write`, `remember`, or `finish`.
    case book(Book)
    /// A book or series for `mark`, with where I typed I stopped.
    case mark(MarkMatch)
    /// Nothing matched. Choosing it runs `add` with the same text.
    case noMatch(verb: CommandVerb, query: String)
    /// Before I type: a book I'm reading. Choosing it runs `remember`.
    case current(Book)

    /// The text for rows that aren't a book.
    public var text: String? {
        switch self {
        case .verb(let verb): verb.rawValue
        case .noMatch(.remember, let query): "No book matches '\(query)'"
        case .noMatch(_, let query): "No current read matches '\(query)'"
        case .book, .mark, .current: nil
        }
    }
}

/// What Return does with the highlighted row.
public enum CommandChoice: Equatable {
    /// Put the verb in the field and keep typing.
    case fill(CommandVerb)
    /// Open the add screen with this text.
    case add(String)
    case run(CommandVerb, Book, location: String?)
    case nothing
}

public enum CommandSuggestions {
    /// Up to 5 rows. `write`, `finish`, and `mark` look at current reads, and
    /// `remember` at every book. `add` has none.
    public static func rows(for command: ParsedCommand, in books: [Book], limit: Int = 5) -> [CommandRow] {
        if command.isBlank {
            let reading = LibraryOrdering.currentReads(books)
            if !reading.isEmpty { return reading.prefix(limit).map(CommandRow.current) }
        }
        guard let verb = command.verb else {
            return command.verbCandidates.prefix(limit).map(CommandRow.verb)
        }
        let query = command.query
        let found: [CommandRow]
        switch verb {
        case .add:
            return []
        case .write, .finish:
            found = BookMatcher.match(query, in: books.filter(\.isCurrent), limit: limit).map(CommandRow.book)
        case .remember:
            found = BookMatcher.match(query, in: books, limit: limit).map(CommandRow.book)
        case .mark:
            found = BookMatcher.matchMark(query, in: books, limit: limit).map(CommandRow.mark)
        }
        if found.isEmpty, !query.isEmpty {
            return [.noMatch(verb: verb, query: query)]
        }
        return found
    }

    /// Return does nothing for `finish` or `add` with no text (a stray `f`
    /// can't finish a book), or with no rows.
    public static func choice(for command: ParsedCommand, row: CommandRow?) -> CommandChoice {
        if case .current(let book)? = row { return .run(.remember, book, location: nil) }
        guard let verb = command.verb else {
            if case .verb(let highlighted)? = row { return .fill(highlighted) }
            return .nothing
        }
        if command.query.isEmpty, verb == .finish || verb == .add { return .nothing }
        if verb == .add { return .add(command.query) }
        switch row {
        case .book(let book)?: return .run(verb, book, location: nil)
        case .mark(let match)?: return .run(verb, match.book, location: match.location)
        case .noMatch(_, let query)?: return .add(query)
        case .verb?, .current?, nil: return .nothing
        }
    }
}
