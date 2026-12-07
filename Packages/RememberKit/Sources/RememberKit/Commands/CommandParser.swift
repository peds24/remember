import Foundation

public enum CommandParser {
    /// Splits at the first run of whitespace. The first word is matched as a
    /// case-insensitive prefix of each verb.
    public static func parse(_ text: String) -> ParsedCommand {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let word: Substring
        let rest: Substring
        if let space = trimmed.firstIndex(where: \.isWhitespace) {
            word = trimmed[..<space]
            rest = trimmed[space...].drop(while: \.isWhitespace)
        } else {
            word = trimmed[...]
            rest = ""
        }
        let typed = word.lowercased()
        let candidates = CommandVerb.allCases.filter { $0.rawValue.hasPrefix(typed) }
        return ParsedCommand(verb: candidates.count == 1 ? candidates[0] : nil,
                             query: String(rest), verbCandidates: candidates)
    }
}
